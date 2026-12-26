with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Finalization;
with Ada.IO_Exceptions;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.SHA256;
with Hostkit.FS;
with Hostkit.Metadata;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Integrations.JSON_CLI;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Integrations.Quality;
with Quality_Manager.Integrations.Runner;
with Quality_Manager.Integrations.Summary;
with Quality_Manager.Storage;

package body Quality_Manager.Deployment is
   package P renames Quality_Manager.Integrations.Processes;
   package J renames Quality_Manager.Integrations.JSON_CLI;
   --  Status reads the whole portfolio. Reserve 90 seconds of the assessment
   --  driver's 450-second export budget for the other deployment probes.
   Portfolio_Status_Seconds : constant Positive := 360;
   package Paths is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use Quality_Manager.Results;
   use type Jsonlib.Documents.Value_Kind;
   use type Hostkit.Metadata.Identity_Field;
   type Input_File is new Ada.Finalization.Limited_Controlled with record
      Handle : Ada.Streams.Stream_IO.File_Type;
   end record;
   overriding procedure Finalize (Item : in out Input_File);
   overriding procedure Finalize (Item : in out Input_File) is
   begin
      if Ada.Streams.Stream_IO.Is_Open (Item.Handle) then Ada.Streams.Stream_IO.Close (Item.Handle); end if;
   end Finalize;

   function Accepted (Value : Observation) return Boolean is (Value.Valid);
   function Fingerprint (Value : Observation) return String is
     (if Value.Valid then To_String (Value.Input_SHA256) else "");

   function Digest (Path : String) return String is
      File : Input_File;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. 65_536);
      Last : Ada.Streams.Stream_Element_Offset;
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
   begin
      Ada.Streams.Stream_IO.Open (File.Handle, Ada.Streams.Stream_IO.In_File, Path);
      while not Ada.Streams.Stream_IO.End_Of_File (File.Handle) loop
         Ada.Streams.Stream_IO.Read (File.Handle, Buffer, Last);
         GNAT.SHA256.Update (Hash, Buffer (1 .. Last));
      end loop;
      return GNAT.SHA256.Digest (Hash);
   end Digest;

   function Executable (Settings : Quality_Manager.Config.Settings; Role : Tool_Role) return String is
     (case Role is
         when Quality => To_String (Settings.Ada_Quality_Executable),
         when Summary => To_String (Settings.Ada_Quality_Summary_Executable),
         when Improve => To_String (Settings.Improve_Executable),
         when Runner => To_String (Settings.Model_Runner_Executable),
         when Native_Evidence => To_String (Settings.Model_Runner_Evidence_Executable));

   function Complete_Identities (Expected : Expectations) return Boolean is
   begin
      for Identity of P.String_Vectors.Vector'
        ([Expected.Deployment_Identity, Expected.Coordinator_Identity, Expected.Quality_Identity,
          Expected.Improve_Identity])
      loop
         if Length (Identity) = 0 then return False; end if;
      end loop;
      return True;
   end Complete_Identities;

   procedure Inspect
     (Settings : Quality_Manager.Config.Settings; Expected : Expectations;
      Value : out Observation; Result : out Operation_Result; Improve_Probe : Improve_Identity_Probe := null;
      Wait_For_Quality : Boolean := True; Status_Project : Natural := 0) is
      Seen : Paths.Set;
      Binding : Unbounded_String;
      Valid : Boolean := True;
      Inputs_Before : Unbounded_String;
      Store : Quality_Manager.Storage.Store;
      Closed : Operation_Result;

      procedure Reject (Detail : String; Kind : Result_Kind := Invalid_Request) is
      begin
         if Valid then Result := Make_Result (Kind, Detail, "qm.deployment.inspection"); end if;
         Valid := False;
      end Reject;

      procedure Bind (Text : String) is
      begin
         Append (Binding, Text'Length'Image & ":" & Text);
      end Bind;

      procedure Check_Path (Path : String; Directory, Writable : Boolean; Distinct : Boolean := False) is
         Canonical : constant String := Hostkit.FS.Canonical_Path (Path);
         use type Ada.Directories.File_Kind;
         Revision : constant Hostkit.Metadata.Entry_Revision := Hostkit.Metadata.Entry_Revision_Of (Canonical);
         Identity : constant Hostkit.Metadata.Entry_Identity := Hostkit.Metadata.Entry_Identity_Of (Canonical);
      begin
         if not Valid then return; end if;
         if Canonical = "" or else not Hostkit.FS.Is_Owner_Readable (Path) then
            Reject ("required deployment path is missing or unreadable: " & Path, Not_Found);
         elsif Ada.Directories.Kind (Canonical) /=
           (if Directory then Ada.Directories.Directory else Ada.Directories.Ordinary_File)
         then
            Reject ("deployment path has the wrong kind: " & Path);
         elsif not Revision.Available or else not Identity.Available then
            Reject ("deployment filesystem identity or permissions unavailable: " & Path, Incompatible_Contract);
         elsif Directory and then (Revision.Mode / 64) mod 2 = 0 then
            Reject ("deployment directory lacks owner search permission: " & Path, Authorization_Required);
         elsif Writable and then not Hostkit.FS.Is_Owner_Writable (Path) then
            Reject ("deployment path lacks owner write permission: " & Path, Authorization_Required);
         elsif Distinct and then
           (for some Other of Seen => Hostkit.Metadata.Same_File (Canonical, Other))
         then
            Reject ("deployment paths alias the same filesystem location: " & Path);
         else
            if Distinct then Seen.Insert (Canonical); end if;
            Bind (Canonical);
            Bind (Identity.Volume'Image & ":" & Identity.File_Number'Image & ":" & Identity.Generation_High'Image
                  & ":" & Identity.Generation_Low'Image);
            Bind (Revision.Mode'Image & ":" & Revision.User_Id'Image & ":" & Revision.Group_Id'Image);
         end if;
      end Check_Path;

      procedure Check_Filesystem is
      begin
         Check_Path (To_String (Settings.Production.Root), True, False, True);
         Check_Path (To_String (Settings.Production.State_Directory), True, True, True);
         Check_Path (To_String (Settings.Production.Backup_Directory), True, True, True);
         Check_Path (To_String (Settings.Production.Restore_Staging), True, True, True);
         Check_Path (To_String (Settings.Coordinator_Database), False, True, True);
         Check_Path (To_String (Settings.Quality_Database), False, True, True);
         Check_Path (To_String (Settings.Improve_State), False, True, True);
         Check_Path (To_String (Settings.Quality_Policy), False, False);
         Check_Path (To_String (Settings.Improve_Config), False, False);
      end Check_Filesystem;

      procedure Check_Executables is
      begin
         for Role in Tool_Role loop
            exit when not Valid;
            declare
               Path : constant String := Executable (Settings, Role);
               Hash : constant String := To_String (Expected.Executable_SHA256 (Role));
            begin
               if Hash'Length /= 64 or else (for some C of Hash => C not in '0' .. '9' | 'a' .. 'f') then
                  Reject ("missing qualified executable digest: " & Role'Image, Incompatible_Contract);
               elsif not Hostkit.FS.Is_Executable (Path) then
                  Reject ("configured executable is missing or not executable: " & Role'Image, Not_Found);
               elsif Digest (Path) /= Hash then
                  Reject ("configured executable differs from qualified identity: " & Role'Image, Stale_Evidence);
               else
                  Bind (Role'Image & ":" & Hostkit.FS.Canonical_Path (Path) & ":" & Hash);
               end if;
            end;
         end loop;
      end Check_Executables;

      procedure Bind_Policies is
      begin
         Bind (Digest (To_String (Settings.Quality_Policy)));
         Bind (Digest (To_String (Settings.Improve_Config)));
      end Bind_Policies;

      procedure Check_Identities is
         Quality_Adapter : Quality_Manager.Integrations.Quality.Adapter;
         Identity : Unbounded_String;
      begin
         Quality_Manager.Storage.Open (Store, To_String (Settings.Coordinator_Database), False, Result);
         if Result.Kind /= Success then Valid := False; return; end if;
         Identity := To_Unbounded_String (Quality_Manager.Storage.Identity (Store));
         Quality_Manager.Storage.Close (Store, Closed);
         if Closed.Kind /= Success then Result := Closed; Valid := False; return; end if;
         if Identity /= Expected.Coordinator_Identity then
            Reject ("coordinator database identity mismatch", Stale_Evidence); return;
         end if;
         Bind (To_String (Identity));
         Quality_Manager.Integrations.Quality.Initialize
           (Quality_Adapter, To_String (Settings.Ada_Quality_Executable), To_String (Settings.Quality_Database));
         Quality_Manager.Integrations.Quality.Resolve_Database_Identity
           (Quality_Adapter, Identity, Result, Wait_For_Quality);
         if Result.Kind /= Success then Valid := False; return; end if;
         if Identity /= Expected.Quality_Identity then
            Reject ("Ada Quality database identity mismatch", Stale_Evidence);
         else Bind (To_String (Identity)); end if;
         if not Valid then return; end if;
         Improve_Probe (To_String (Settings.Improve_State), Identity, Result);
         if Result.Kind /= Success then Valid := False; return; end if;
         if Identity /= Expected.Improve_Identity then Reject ("Improve state identity mismatch", Stale_Evidence);
         else Bind (To_String (Identity)); end if;
      end Check_Identities;

      procedure Check_Summary_Source (Doc : Jsonlib.Documents.Document; Source : Jsonlib.Documents.Node) is
      begin
         if not Doc.Has_Member (Source, "application") or else not Doc.Has_Member (Source, "database_schema_version")
           or else not Doc.Has_Member (Source, "snapshot")
         then
            Reject ("Summary source identity is incomplete", Incompatible_Contract); return;
         end if;
         if Doc.Kind (Doc.Member (Source, "application")) /= Jsonlib.Documents.String_Value
           or else Doc.As_String (Doc.Member (Source, "application")) /= "ada_quality"
           or else Doc.Kind (Doc.Member (Source, "database_schema_version")) /= Jsonlib.Documents.Integer_Value
           or else Doc.As_Integer (Doc.Member (Source, "database_schema_version")) /= 8
           or else Doc.Kind (Doc.Member (Source, "snapshot")) /= Jsonlib.Documents.String_Value
           or else Doc.As_String (Doc.Member (Source, "snapshot"))'Length /= 24
         then
            Reject ("Summary source contract is incompatible", Incompatible_Contract); return;
         end if;
         declare
            Snapshot : constant String := Doc.As_String (Doc.Member (Source, "snapshot"));
         begin
            if Snapshot (Snapshot'First .. Snapshot'First + 7) /= "fnv1a64:"
              or else (for some C of Snapshot (Snapshot'First + 8 .. Snapshot'Last) => C not in '0' .. '9' | 'a' .. 'f')
            then
               Reject ("Summary source snapshot is malformed", Incompatible_Contract); return;
            end if;
         end;
      end Check_Summary_Source;

      procedure Check_Summary (Response : J.Response) is
         Doc : Jsonlib.Documents.Document;
         Error : Jsonlib.Errors.Error_Info;
         Source, Data : Jsonlib.Documents.Node;
      begin
         Jsonlib.Parsers.Parse (To_String (Response.Document), Doc, Error);
         if Jsonlib.Errors.Failed (Error) or else not Doc.Has_Member (Doc.Root, "source")
           or else not Doc.Has_Member (Doc.Root, "data") or else not Doc.Has_Member (Doc.Root, "selection")
         then
            Reject ("Summary omits required report provenance", Incompatible_Contract); return;
         end if;
         Source := Doc.Member (Doc.Root, "source");
         Data := Doc.Member (Doc.Root, "data");
         if Doc.Kind (Source) /= Jsonlib.Documents.Object_Value
           or else Doc.Kind (Data) /= Jsonlib.Documents.Object_Value
           or else Doc.Kind (Doc.Member (Doc.Root, "selection")) /= Jsonlib.Documents.Object_Value
         then
            Reject ("Summary has unsupported provenance or data kinds", Incompatible_Contract); return;
         end if;
         Check_Summary_Source (Doc, Source);
         if not Valid then return; end if;
         for Key of P.String_Vectors.Vector'
           ([To_Unbounded_String ("totals"), To_Unbounded_String ("projects"),
             To_Unbounded_String ("common_violations"),
             To_Unbounded_String ("findings_by_indicator"), To_Unbounded_String ("regression_summary"),
             To_Unbounded_String ("activity")])
         loop
            if not Doc.Has_Member (Data, To_String (Key)) then
               Reject ("Summary data is incomplete", Incompatible_Contract); return;
            end if;
         end loop;
      end Check_Summary;

      procedure Check_Contracts is
         Adapter : Quality_Manager.Integrations.Runner.Adapter;
         Summary_Adapter : Quality_Manager.Integrations.Summary.Adapter;
         Response : J.Response;
         Args, Environment : P.String_Vectors.Vector;
         Doc : Jsonlib.Documents.Document;
         Error : Jsonlib.Errors.Error_Info;
      begin
         Quality_Manager.Integrations.Runner.Initialize
           (Adapter, To_String (Settings.Model_Runner_Executable));
         Quality_Manager.Integrations.Runner.Capabilities (Adapter, Response);
         if Response.Status.Kind /= Success then Result := Response.Status; Valid := False; return; end if;
         Bind (To_String (Response.Document));
         Quality_Manager.Integrations.Summary.Initialize
           (Summary_Adapter, To_String (Settings.Ada_Quality_Summary_Executable),
            To_String (Settings.Quality_Database));
         Quality_Manager.Integrations.Summary.Read_Portfolio (Summary_Adapter, Response);
         if Response.Status.Kind /= Success then Result := Response.Status; Valid := False; return; end if;
         Check_Summary (Response);
         if not Valid then return; end if;
         Bind (To_String (Response.Document));
         Args := [To_Unbounded_String ("--config"), Settings.Improve_Config, To_Unbounded_String ("--database"),
                  Settings.Quality_Database, To_Unbounded_String ("--state"), Settings.Improve_State,
                  To_Unbounded_String ("--format"), To_Unbounded_String ("json"), To_Unbounded_String ("status")];
         if Status_Project = 0 then
            Args.Append (To_Unbounded_String ("--all"));
         else
            declare
               Id : constant String := Status_Project'Image;
            begin
               Bind ("improve.status.project:" & Id (2 .. Id'Last));
               Args.Append (To_Unbounded_String ("--project"));
               Args.Append (To_Unbounded_String (Id (2 .. Id'Last)));
            end;
         end if;
         Environment.Append (To_Unbounded_String ("PATH=" & Ada.Environment_Variables.Value ("PATH", "/usr/bin:/bin")));
         J.Execute (To_String (Settings.Improve_Executable), Args, "", Environment, J.Improve_Contract,
                    2, Portfolio_Status_Seconds, 1_048_576, Response, "command", "status");
         if Diagnostic_Strings.To_String (Response.Status.Upstream_Code) = "qm.process.timeout" then
            Result := Make_Result (Temporarily_Unavailable,
              "Improve status " & (if Status_Project = 0 then "--all" else "--project" & Status_Project'Image)
              & " exceeded" & Portfolio_Status_Seconds'Image & " seconds", "qm.process.timeout");
            Valid := False;
            return;
         end if;
         if Response.Status.Kind /= Success then Result := Response.Status; Valid := False; return; end if;
         Jsonlib.Parsers.Parse (To_String (Response.Document), Doc, Error);
         if Jsonlib.Errors.Failed (Error) or else not Doc.Has_Member (Doc.Root, "data") then
            Reject ("Improve status response has no complete versioned data", Incompatible_Contract); return;
         end if;
         if Doc.Kind (Doc.Member (Doc.Root, "data")) /= Jsonlib.Documents.Object_Value then
            Reject ("Improve status data has an unsupported kind", Incompatible_Contract); return;
         end if;
         declare
            Data : constant Jsonlib.Documents.Node := Doc.Member (Doc.Root, "data");
         begin
            if not Doc.Has_Member (Data, "projects")
              or else Doc.Kind (Doc.Member (Data, "projects")) /= Jsonlib.Documents.Array_Value
            then
               Reject ("Improve status omits required project inventory", Incompatible_Contract); return;
            end if;
            if Status_Project /= 0 then
               declare
                  Projects : constant Jsonlib.Documents.Node := Doc.Member (Data, "projects");
                  function Matches (Item : Jsonlib.Documents.Node) return Boolean is
                    (Doc.Kind (Item) = Jsonlib.Documents.Object_Value and then Doc.Has_Member (Item, "project_id")
                     and then Doc.Kind (Doc.Member (Item, "project_id")) = Jsonlib.Documents.Integer_Value
                     and then Doc.As_Integer (Doc.Member (Item, "project_id")) = Long_Long_Integer (Status_Project));
               begin
                  if Doc.Length (Projects) /= 1 or else not Matches (Doc.Element (Projects, 1)) then
                     Reject ("Improve status returned the wrong project", Incompatible_Contract);
                     return;
                  end if;
               end;
            end if;
         end;
         Bind (To_String (Response.Document));
      end Check_Contracts;
   begin
      Value := (Valid => False, Input_SHA256 => Null_Unbounded_String);
      Result := Make_Result (Success);
      if not Settings.Production.Validated
        or else Settings.Production.Deployment_Identity /= Expected.Deployment_Identity
        or else not Complete_Identities (Expected) or else Improve_Probe = null
      then
         Result := Make_Result (Invalid_Request, "complete independently selected deployment identities are required",
                                "qm.deployment.identities"); return;
      end if;
      Bind (To_String (Expected.Deployment_Identity));
      Check_Filesystem;
      if Valid then Check_Executables; end if;
      if Valid then Bind_Policies; end if;
      Inputs_Before := Binding;
      if Valid then Check_Identities; end if;
      if Valid then Check_Contracts; end if;
      if Valid then
         declare
            Evidence : constant Unbounded_String := Binding;
         begin
            Binding := Null_Unbounded_String;
            Bind (To_String (Expected.Deployment_Identity));
            Seen.Clear;
            Check_Filesystem;
            Check_Executables;
            Bind_Policies;
            if Binding /= Inputs_Before then
               Reject ("deployment inputs changed during inspection", Stale_Evidence);
            else
               Binding := Evidence;
            end if;
         end;
      end if;
      if Valid then
         Value := (Valid => True, Input_SHA256 => To_Unbounded_String (GNAT.SHA256.Digest (To_String (Binding))));
         Result := Make_Result (Success);
      end if;
   exception
      when Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error | Ada.IO_Exceptions.Data_Error =>
         if Quality_Manager.Storage.Is_Open (Store) then Quality_Manager.Storage.Close (Store, Closed); end if;
         Value := (Valid => False, Input_SHA256 => Null_Unbounded_String);
         Result := Make_Result (Execution_Error, "deployment input could not be inspected read-only",
                                "qm.deployment.read");
   end Inspect;
end Quality_Manager.Deployment;
