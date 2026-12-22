with Ada.Command_Line; use Ada.Command_Line;
with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Hostkit.Metadata;
with Interfaces;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Candidates;
with Quality_Manager.Identities;
with Quality_Manager.Maintenance;
with Quality_Manager.Model;
with Quality_Manager.Production;
with Quality_Manager.Recovery;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Releases;
with Quality_Manager.Results;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;

--  Read a consistent snapshot with independently retained release and assessment identities.
procedure QM_Reconcile_Release is
   package D renames Jsonlib.Documents;
   package S renames Quality_Manager.Storage;
   package Q renames Quality_Manager.Production;
   package R renames Quality_Manager.Results;
   package M renames Quality_Manager.Model;
   package I renames Quality_Manager.Identities;
   package A renames Quality_Manager.Release_Artifacts;
   package Recovery renames Quality_Manager.Recovery;
   package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use type R.Result_Kind;
   use type M.Work_State;
   use type D.Value_Kind;
   function U (Value : String) return Unbounded_String renames To_Unbounded_String;
   function H (Value : String) return String renames GNAT.SHA256.Digest;
   DB : aliased S.Store;
   Pending : Recovery.Recovery_Vectors.Vector;
   Context : Quality_Manager.Releases.Context;
   Current : aliased Quality_Manager.Maintenance.Evidence_Identity;
   Status : R.Operation_Result;
   Bundle, Rows : Unbounded_String;
   Doc : D.Document;
   Error : Jsonlib.Errors.Error_Info;
   Work_Ids, Executions, Invocations : Sets.Set;
   Invalid : exception;
   Phase : Natural := 0;

   procedure Require (Ok : Boolean) is
   begin
      if not Ok then raise Invalid; end if;
   end Require;

   function Field (Obj : D.Node; Key : String) return String is
      Node : constant D.Node := Doc.Member (Obj, Key);
   begin
      Require (D.Is_Present (Node) and then Doc.Kind (Node) = D.String_Value and then Doc.As_String (Node) /= "");
      return Doc.As_String (Node);
   end Field;

   procedure Reconcile (Key, Source, Target : String; References : Sets.Set) is
      Candidate : Quality_Manager.Candidates.Evidence;
      Work : S.Schema.Work_Item;
      Row : S.Stored_Entity;
      V : S.Schema.Verification;
      Project : constant D.Node := Doc.Member (Doc.Root, "project");
   begin
      Phase := 5;
      S.Decoding.Read_Work (DB, Key, Work, Status);
      Require (Status.Kind = R.Success and then Work.Work_Id = Key and then Work.State = M.Verified
               and then Length (Work.Global_Remediation) > 0 and then Work.Planned_Source_Fingerprint = Source
               and then Work.Project.Quality_Database_Id = Field (Project, "quality_database_id")
               and then Work.Project.Canonical_Path = Field (Project, "canonical_path")
               and then Work.Project.Quality_Project_Id = Positive (Doc.As_Integer
                 (Doc.Member (Project, "quality_project_id"))));
      Phase := 6;
      S.Read_Candidate (DB, Key, Candidate, Status);
      Require (Status.Kind = R.Success and then Candidate.Target_Satisfied
               and then References.Contains (To_String (Candidate.Final_Verification))
               and then References.Contains ("candidate-qualification:" & To_String (Candidate.Qualification_Digest))
               and then References.Contains ("integration-outcome:" & To_String (Candidate.Integration_Operation)));
      Phase := 7;
      S.Read (DB, To_String (Candidate.Final_Verification), Row, Status);
      Require (Status.Kind = R.Success);
      S.Decoding.Decode_Verification (Row, V, Status);
      Require (Status.Kind = R.Success and then V.Work_Id = Key and then I.Equal (V.Assessment.Project, Work.Project)
               and then V.Native_Result = "COMPLETED_STATE" and then V.Improve_Result = "verified"
               and then Natural'Value (To_String (V.Regression_Result)) = 0
               and then V.Source_Fingerprint = Target and then V.Candidate_Revision = Target
               and then V.Source_Fingerprint = Candidate.Candidate_Source
               and then V.Composite_Key = I.Canonical_Digest
                 ([I.Text_Value (Key), I.Number_Value (Interfaces.Unsigned_64 (V.Assessment.Run_Id)),
                   I.Text_Value (To_String (V.Contract_Digest))]));
      Phase := 8;
      Work_Ids.Insert (To_String (Work.Global_Remediation));
      Executions.Insert (To_String (Candidate.Native.Operation_Id));
      Invocations.Insert (To_String (Candidate.Native.Invocation_Id));
      Append (Rows, H (To_String (Work.Global_Remediation)) & " " & H (To_String (Candidate.Native.Operation_Id))
              & " " & H (To_String (Candidate.Native.Invocation_Id)) & " " & H (To_String (Row.Payload))
              & " " & H (Quality_Manager.Candidates.Encode (Candidate)) & ASCII.LF);
   end Reconcile;

   procedure Inspect is
      Chain : constant D.Node := Doc.Member (Doc.Root, "remediation_chain");
   begin
      Require (Doc.Kind (Chain) = D.Array_Value and then Doc.Length (Chain) in 1 .. 127);
      for Index in 1 .. Doc.Length (Chain) loop
         declare
            Edge : constant D.Node := Doc.Element (Chain, Index);
            Records : constant D.Node := Doc.Member (Edge, "records");
            References, Work : Sets.Set;
         begin
            Require (Doc.Kind (Records) = D.Array_Value);
            for Number in 1 .. Doc.Length (Records) loop
               declare
                  Ref : constant D.Node := Doc.Element (Records, Number);
                  Key : constant String := Field (Ref, "key");
               begin
                  References.Include (Key);
                  if Field (Ref, "kind") = "WORK_ITEM_RECORD" then Work.Insert (Key); end if;
               end;
            end loop;
            Require (not Work.Is_Empty);
            for Key of Work loop
               Reconcile (Key, Field (Edge, "from_source"), Field (Edge, "to_source"), References);
            end loop;
         end;
      end loop;
   end Inspect;

   procedure Compare_Restore is
      use type S.Record_Kind;
      Before, After : Sets.Set;
      Restored : S.Store;

      procedure Inventory (Item : in out S.Store; Keys : in out Sets.Set) is
         Values : S.Entity_Vectors.Vector;
         Seen, Attempts : Sets.Set;
      begin
         for Kind in S.Record_Kind loop
            if Kind in S.Work_Item_Record | S.Attempt_Record | S.Dispatch_Record | S.Journal_Record
              | S.Candidate_Record | S.Verification_Record
            then
               S.List (Item, Kind, Values, 100_000, Status);
               Require (Status.Kind = R.Success);
               if Kind in S.Work_Item_Record | S.Attempt_Record then Require (not Values.Is_Empty); end if;
               for Value of Values loop
                  Require (Value.Kind = Kind and then Length (Value.Entity_Key) > 0);
                  Keys.Insert (I.Canonical_Digest
                    ([I.Text_Value (Kind'Image), I.Text_Value (To_String (Value.Entity_Key)),
                      I.Text_Value (To_String (Value.State)), I.Text_Value (H (To_String (Value.Payload))),
                      I.Text_Value (Value.Terminal'Image), I.Number_Value (Value.Generation)]));
                  if Kind = S.Attempt_Record then
                     Jsonlib.Parsers.Parse (To_String (Value.Payload), Doc, Error);
                     Require (not Jsonlib.Errors.Failed (Error) and then Value.Terminal);
                     Seen.Insert (Field (Doc.Root, "execution_identity"));
                     declare
                        Number : constant Positive :=
                          Positive (Doc.As_Integer (Doc.Member (Doc.Root, "attempt_number")));
                     begin
                        Attempts.Insert (I.Canonical_Digest
                          ([I.Text_Value (Field (Doc.Root, "dispatch_id")),
                            I.Number_Value (Interfaces.Unsigned_64 (Number))]));
                     end;
                  end if;
               end loop;
            end if;
         end loop;
      end Inventory;
   begin
      Phase := 11;
      Require (Pending.Is_Empty and then not Hostkit.Metadata.Same_File (Argument (1), Argument (3)));
      Inventory (DB, Before);
      S.Open (Restored, Argument (3), False, Status, Require_Existing => True);
      Require (Status.Kind = R.Success and then S.Identity (Restored) = Argument (2));
      Inventory (Restored, After);
      S.Close (Restored, Status);
      Require (Status.Kind = R.Success and then Sets."=" (Before, After));
      Ada.Text_IO.Put_Line ("matched_records=" & Before.Length'Image);
   exception
      when others =>
         if S.Is_Open (Restored) then S.Close (Restored, Status); end if;
         raise;
   end Compare_Restore;

   procedure Publish is
      Bytes : constant String := "release-reconciliation-v1 " & Argument (9) & " " & H (Argument (2))
        & " " & Argument (3) & " " & Argument (8) & ASCII.LF & To_String (Rows);
   begin
      A.Write_Signed (Argument (13), Argument (10), Argument (12), Bytes, Status);
      Require (Status.Kind = R.Success);
      A.Verify_Exact (Argument (13), Argument (11), Argument (12), H (Bytes), Status);
      Require (Status.Kind = R.Success);
   end Publish;
begin
   Set_Exit_Status (Failure);
   if Argument_Count not in 2 | 3 | 9 | 13 then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "DB STORE [RESTORED_DB | RELEASE ASSESSMENT "
                            & "SOURCE POLICY TOOL BUNDLE_SHA256 RUN [SECRET PUBLIC KEY_SHA256 OUTPUT]]");
      return;
   end if;
   Phase := 1;
   S.Open (DB, Argument (1), False, Status, Require_Existing => True);
   Require (Status.Kind = R.Success and then Argument (2) /= "" and then S.Identity (DB) = Argument (2));
   Phase := 2;
   Recovery.Reconstruct (DB, 100_000, Pending, Status);
   Require (Status.Kind = R.Success);
   Ada.Text_IO.Put_Line ("pending_recovery=" & Pending.Length'Image);
   if Argument_Count = 3 then
      Compare_Restore;
   elsif Argument_Count > 3 then
      Phase := 3;
      Require ((for all J in 5 .. 7 => Argument (J) /= "")
               and then Q.Hex (Argument (3)) and then Q.Hex (Argument (8)) and then Q.Hex (Argument (9))
               and then (Argument_Count = 9 or else Q.Hex (Argument (12))));
      Current := (Positive'Value (Argument (4)), True, U (Argument (5)), U (Argument (5)),
                  U (Argument (6)), U (Argument (6)), U (Argument (7)), U (Argument (7)), False);
      Quality_Manager.Releases.Initialize (Context, DB'Unchecked_Access);
      Quality_Manager.Releases.Read_Evidence (Context, Argument (3), Current'Access, Bundle, Status);
      Require (Status.Kind = R.Success and then H (To_String (Bundle)) = Argument (8));
      Phase := 4;
      Jsonlib.Parsers.Parse
        (To_String (Bundle), Doc, Error, (Max_Depth => 32, Max_Length => 16 * 1_024 * 1_024,
                                        Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error));
      Inspect;
   end if;
   Phase := 9;
   S.Close (DB, Status);
   Require (Status.Kind = R.Success and then Pending.Is_Empty);
   if Argument_Count = 13 then
      Phase := 10;
      Publish;
   end if;
   if Argument_Count > 3 then
      Ada.Text_IO.Put_Line ("reconciled=" & Work_Ids.Length'Image & " bundle=" & Argument (8));
   end if;
   Set_Exit_Status (Success);
exception
   when others =>
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "reconciliation refused at step" & Phase'Image);
      if S.Is_Open (DB) then S.Close (DB, Status); end if;
end QM_Reconcile_Release;
