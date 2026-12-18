separate (Quality_Manager.Releases)
procedure Read_Evidence
     (Item : in out Context; Release_Id : String;
      Expected : access constant Quality_Manager.Maintenance.Evidence_Identity;
      Verified_Bundle : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result) is
   Candidate : Quality_Manager.Storage.Schema.Release;
   Evidence  : Quality_Manager.Storage.Stored_Entity;
   Digest      : Unbounded_String;
   Chunk_Count : Natural := 0;
   Bundle      : Unbounded_String;
   References : Evidence_References;
   Chain : Unbounded_String;
   Attempt : Positive;

   procedure Parse_Envelope is
      Payload       : constant String := To_String (Evidence.Payload);
      Break         : constant Natural := Ada.Strings.Fixed.Index (Payload, ASCII.LF & "");
      Prefix        : constant String := "digest=";
      Chunks_Prefix : constant String := "chunks=";
   begin
      if Break = 0 then
         Result := Make_Result
           (Integrity_Error, "release evidence envelope is corrupt", "qm.release.evidence");
         return;
      elsif Payload'Length <= Prefix'Length then
         Result := Make_Result
           (Integrity_Error, "release evidence envelope is corrupt", "qm.release.evidence");
         return;
      elsif Payload (Payload'First .. Payload'First + Prefix'Length - 1) /= Prefix then
         Result := Make_Result
           (Integrity_Error, "release evidence envelope is corrupt", "qm.release.evidence");
         return;
      end if;
      Digest := To_Unbounded_String (Payload (Payload'First + Prefix'Length .. Break - 1));
      declare
         Declaration : constant String := Payload (Break + 1 .. Payload'Last);
      begin
         if Declaration'Length <= Chunks_Prefix'Length then
            Result := Make_Result
              (Integrity_Error, "release evidence chunk declaration is corrupt", "qm.release.evidence");
            return;
         elsif Declaration
           (Declaration'First .. Declaration'First + Chunks_Prefix'Length - 1) /= Chunks_Prefix
         then
            Result := Make_Result
              (Integrity_Error, "release evidence chunk declaration is corrupt", "qm.release.evidence");
            return;
         end if;
         begin
            Chunk_Count := Natural'Value
              (Declaration (Declaration'First + Chunks_Prefix'Length .. Declaration'Last));
         exception
            when Constraint_Error =>
               Result := Make_Result
                 (Integrity_Error, "release evidence chunk count is invalid", "qm.release.evidence");
               return;
         end;
      end;
      if Chunk_Count > 16_384 then
         Result := Make_Result (Resource_Limit, "release evidence chunk limit exceeded", "qm.release.evidence-limit");
      elsif Chunk_Count = 0 then
         Result := Make_Result
           (Integrity_Error, "release evidence has no chunks", "qm.release.evidence");
      else
         Result := Make_Result (Success);
      end if;
   end Parse_Envelope;

   procedure Read_Chunks is
   begin
      for Chunk in 1 .. Chunk_Count loop
         declare
            Part : Quality_Manager.Storage.Stored_Entity;
         begin
            Quality_Manager.Storage.Read
              (Item.Database.all, Evidence_Chunk_Key (Release_Id, Candidate.Generation, Chunk, Attempt),
               Part, Result);
            if Result.Kind /= Success then
               Result := Make_Result
                 (Integrity_Error, "release evidence chunk is missing", "qm.release.evidence-chunk");
               return;
            elsif Part.Kind /= Quality_Manager.Storage.Release_Record then
               Result := Make_Result
                 (Integrity_Error, "release evidence chunk is invalid", "qm.release.evidence-chunk");
               return;
            elsif To_String (Part.State) /= "CHUNK" then
               Result := Make_Result
                 (Integrity_Error, "release evidence chunk is invalid", "qm.release.evidence-chunk");
               return;
            elsif not Part.Terminal then
               Result := Make_Result
                 (Integrity_Error, "release evidence chunk is invalid", "qm.release.evidence-chunk");
               return;
            end if;
            Append (Bundle, Part.Payload);
         end;
      end loop;
   end Read_Chunks;

   procedure Verify_Bundle is
      Text   : constant String := To_String (Bundle);
      Actual : constant String := Quality_Manager.Identities.Canonical_Digest
        ([Quality_Manager.Identities.Text_Value (Text)]);
      Document, Expected_Chain : Jsonlib.Documents.Document;
      Error : Jsonlib.Errors.Error_Info;
      Canonical : constant Jsonlib.Serializers.Options := (Sort_Members => True, others => <>);
      function Matches (Name, Value : String) return Boolean is
         Field : Unbounded_String;
      begin
         return String_Field (Document, Document.Root, Name, Field) and then Field = Value;
      end Matches;

      function Matches_Number (Name : String; Value : Natural) return Boolean is
         Field : Natural;
      begin
         return Natural_Field (Document, Document.Root, Name, Field) and then Field = Value;
      end Matches_Number;
   begin
      if To_String (Digest) /= Actual then
         Result := Make_Result
           (Integrity_Error, "release evidence digest mismatch", "qm.release.digest");
      else
         Jsonlib.Parsers.Parse (Text, Document, Error);
         if Jsonlib.Errors.Failed (Error) then
            Result := Make_Result (Integrity_Error, "release bundle is invalid JSON", "qm.release.bundle");
            return;
         end if;
         if not Matches_Number ("schema_version", 2) then
            Result := Make_Result (Incompatible_Contract, "obsolete release bundle requires requalification",
                                   "qm.release.evidence-version");
            return;
         end if;
         if not Matches ("kind", "release-evidence") or else not Matches ("release_id", Release_Id)
           or else not Matches_Number ("generation", Candidate.Generation)
           or else not Matches_Number ("qualification_attempt", Attempt)
           or else not Matches ("qualification", "qualified")
           or else Jsonlib.Serializers.To_String (Document, Document.Member (Document.Root, "project")) /=
             Project_JSON (Candidate.Project)
           or else not Matches ("candidate_commit", To_String (Candidate.Candidate_Commit))
           or else not Matches ("source_fingerprint", To_String (Candidate.Source_Digest))
           or else not Matches ("policy_digest", To_String (Candidate.Policy_Digest))
           or else not Matches ("toolchain_fingerprint", To_String (Candidate.Toolchain))
           or else not Matches ("release_config_digest", To_String (Candidate.Release_Config))
           or else not Matches_Number ("assessment_id", Candidate.Final_Assessment)
           or else Candidate.Final_Assessment = 0
         then
            Result := Make_Result (Integrity_Error, "qualification subject differs", "qm.release.subject");
            return;
         end if;
         Jsonlib.Parsers.Parse (To_String (Chain), Expected_Chain, Error);
         if Jsonlib.Errors.Failed (Error)
           or else Jsonlib.Serializers.To_String
             (Document, Document.Member (Document.Root, "remediation_chain"), Canonical) /=
               Jsonlib.Serializers.To_String (Expected_Chain, Canonical)
         then
            Result := Make_Result (Integrity_Error, "release provenance differs from the exported bundle",
                                   "qm.release.provenance");
         else
            Verified_Bundle := Bundle;
         end if;
      end if;
   end Verify_Bundle;
begin
   Verified_Bundle := Null_Unbounded_String;
   Load_Release (Item, Release_Id, Candidate, Result);
   if Result.Kind /= Success then
      return;
   elsif Candidate.State /= Quality_Manager.Model.Verified then
      Result := Make_Result (Not_Ready, "release candidate is not qualified", "qm.release.not-qualified");
      return;
   end if;
   if Expected /= null and then Candidate.Generation = 1 then
      Result := Make_Result (Not_Ready, "no remediation generation", "qm.release.measurement-only");
      return;
   end if;
   if Expected /= null and then
     (Maintenance.Assessment_Due (Expected.all) or else Candidate.Final_Assessment /= Expected.Assessment_Run
      or else Candidate.Source_Digest /= Expected.Current_Source
      or else Candidate.Policy_Digest /= Expected.Current_Policy
      or else Candidate.Toolchain /= Expected.Current_Toolchain)
   then
      Result := Make_Result (Stale_Evidence, "release assessment differs", "qm.release.changed");
      return;
   end if;
   Resolve_Provenance (Item, Candidate, References, Chain, False, Result);
   if Result.Kind /= Success then return; end if;
   Read_Qualified_Attempt (Item, Candidate, Attempt, Result);
   if Result.Kind /= Success then return; end if;
   Quality_Manager.Storage.Read
     (Item.Database.all, Evidence_Key (Release_Id, Candidate.Generation, Attempt), Evidence, Result);
   if Result.Kind /= Success then
      return;
   end if;
   if Evidence.Kind /= Storage.Release_Record or else not Evidence.Terminal
     or else Evidence.State /= "QUALIFIED" or else Evidence.Generation /= 1
   then
      Result := Make_Result (Integrity_Error, "invalid qualification envelope", "qm.release.header");
      return;
   end if;
   Parse_Envelope;
   if Result.Kind /= Success then
      return;
   end if;
   Read_Chunks;
   if Result.Kind = Success then
      Verify_Bundle;
   end if;
end Read_Evidence;
