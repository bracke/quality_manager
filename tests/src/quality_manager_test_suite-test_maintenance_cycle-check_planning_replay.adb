separate (Quality_Manager_Test_Suite.Test_Maintenance_Cycle)
procedure Check_Planning_Replay is
   package S renames Quality_Manager.Storage;
   use type S.Entity_Vectors.Vector;
   use type S.Stored_Entity;
   type State_List is array (Positive range <>) of Quality_Manager.Model.Work_State;
   Path : constant String := "/tmp/quality-manager-planning-progress-replay.database";
   Local : S.Store;
   Adapter : Quality_Manager.Integrations.Improve.Adapter;
   Rows : S.Entity_Vectors.Vector;
   Work_Id : Unbounded_String;
   Previous : Quality_Manager.Model.Work_State := Quality_Manager.Model.Awaiting_Approval;
   Project : constant Quality_Manager.Identities.Project_Key :=
     (To_Unbounded_String ("123e4567-e89b-12d3-a456-426614174000"),
      7, To_Unbounded_String ("/project"));

   procedure Reconcile (Policy : String := "policy") is
   begin
      Quality_Manager.Planning.Generate_Or_Reconcile
        (Local, Adapter, Project, 2, "candidate-source", Policy, Quality_Manager.Model.Maintenance,
         "planning-progress-replay", Result);
   end Reconcile;

   procedure Check_Enrolled (Audit : Boolean) is
      Name : constant String := Path & ".enrolled-" & Audit'Image;
      Calls : Natural := 0;
      procedure Generate (Plan_Id : out Unbounded_String; Revision : out Positive) is
      begin
         Calls := Calls + 1;
         Plan_Id := To_Unbounded_String ("PLAN-001");
         Revision := 1;
      end Generate;
   begin
      if Ada.Directories.Exists (Name) then Ada.Directories.Delete_File (Name); end if;
      S.Open (Local, Name, True, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "enrolled plan store opens");
      Quality_Manager.Integrations.Improve.Initialize
        (Adapter, "./bin/qm_adapter_fixture", "improve.toml",
         (if Audit then "planning-audit.db" else "quality.db"), "improve.db");
      for Attempt in 1 .. 2 loop
         Quality_Manager.Planning.Generate_Or_Reconcile
           (Local, Adapter, Project, 2, "candidate-source", "policy", Quality_Manager.Model.Maintenance,
            "audit-replay", Result, Generate'Access);
         Assert (Result.Kind = (if Audit then Quality_Manager.Results.Success
                               else Quality_Manager.Results.Authorization_Required),
                 "only the audit is eligible on attempt" & Attempt'Image);
         Assert (Calls = 1, "read the saved revision without regenerating");
      end loop;
      S.List (Local, S.Work_Item_Record, Rows, 10, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then
              Natural (Rows.Length) = (if Audit then 1 else 0), "retain only one exact enrolled audit");
      S.Close (Local, Result);
   end Check_Enrolled;

   function Snapshot return S.Entity_Vectors.Vector is
      All_Rows, Group_Rows : S.Entity_Vectors.Vector;
   begin
      for Kind in S.Record_Kind loop
         S.List (Local, Kind, Group_Rows, 10_000, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "complete replay inventory is readable");
         All_Rows.Append (Group_Rows);
      end loop;
      return All_Rows;
   end Snapshot;

   procedure Check_Interruption (After_Save : Boolean) is
      package P renames Quality_Manager.Integrations.Processes;
      Prior : constant P.Cancellation_Check := P.Current_Fence;
      Journal : S.Entity_Vectors.Vector;
      Status : Quality_Manager.Results.Operation_Result;
      function Continue_Planning return Boolean is
      begin
         S.List (Local, S.Journal_Record, Journal, 10, Status);
         if Status.Kind /= Quality_Manager.Results.Success then return False; end if;
         if Journal.Is_Empty or else Journal.First_Element.State /= "RECONCILING" then return True; end if;
         S.List (Local, S.Work_Item_Record, Rows, 10, Status);
         return Status.Kind = Quality_Manager.Results.Success and then After_Save and then Rows.Is_Empty;
      end Continue_Planning;
   begin
      P.Set_Fence (Continue_Planning'Unrestricted_Access);
      Reconcile;
      P.Set_Fence (Prior);
      Assert (Result.Kind = Quality_Manager.Results.Interrupted,
              "planning must stop at a failed progress check");
      S.List (Local, S.Work_Item_Record, Rows, 10, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then
              Natural (Rows.Length) = Boolean'Pos (After_Save), "interruption preserves the saved prefix");
      S.List (Local, S.Journal_Record, Journal, 10, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Natural (Journal.Length) = 1
              and then Journal.First_Element.State = "RECONCILING", "interrupted plan stays reconcilable");
   exception
      when others =>
         P.Set_Fence (Prior);
         raise;
   end Check_Interruption;

   procedure Check_Replay is
      Before : constant S.Entity_Vectors.Vector := Snapshot;
   begin
      Reconcile;
      Assert (Result.Kind = Quality_Manager.Results.Success,
              "planning replay preserves advanced work: " & Quality_Manager.Results.Message (Result));
      Assert (Snapshot = Before, "planning replay leaves all immutable payloads, progress and events unchanged");
      Reconcile ("substituted-policy");
      Assert (Result.Kind = Quality_Manager.Results.Integrity_Error,
              "advanced-work replay still refuses a substituted policy");
      Assert (Snapshot = Before, "refused policy substitution leaves complete coordinator evidence unchanged");
   end Check_Replay;

   procedure Check_Substitution is
      Altered : S.Store;
      Loaded : S.Schema.Work_Item;
      Before, After : S.Stored_Entity;
      Binding : Quality_Manager.Source_Bindings.Binding;
      File_Name : constant String := Path & ".substituted";
   begin
      for Fault in 1 .. 3 loop
         if Ada.Directories.Exists (File_Name) then Ada.Directories.Delete_File (File_Name); end if;
         S.Open (Altered, File_Name, True, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "substituted immutable work fixture opens");
         S.Decoding.Read_Work (Local, To_String (Work_Id), Loaded, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "advanced exact work is independently read");
         case Fault is
            when 1 => Loaded.Improve_Content_SHA256 := To_Unbounded_String
              ("plan-content-sha256-v2:" & String'[1 .. 64 => 'b']);
            when 2 =>
               Quality_Manager.Source_Bindings.Decode (To_String (Loaded.Owner_Source_Binding), Binding, Result);
               Assert (Result.Kind = Quality_Manager.Results.Success, "original native policy binding is readable");
               Binding.Native_Policy := To_Unbounded_String ("substituted-native-policy");
               Loaded.Owner_Source_Binding := To_Unbounded_String (Quality_Manager.Source_Bindings.Encode (Binding));
            when 3 => Loaded.Finding_Identities := To_Unbounded_String ("substituted-findings");
         end case;
         S.Records.Save (Altered, Loaded, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "conflicting fixture work is retained independently");
         S.Read (Altered, To_String (Work_Id), Before, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "substituted original work row is captured");
         Quality_Manager.Planning.Generate_Or_Reconcile
           (Altered, Adapter, Project, 2, "candidate-source", "policy", Quality_Manager.Model.Maintenance,
            "planning-progress-substitution", Result);
         Assert (Result.Kind = Quality_Manager.Results.Integrity_Error,
                 "planning never adopts substituted immutable work content");
         S.Read (Altered, To_String (Work_Id), After, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success and then Before = After,
                 "refused immutable substitution preserves the exact stored row");
         S.Close (Altered, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "substituted replay fixture closes");
      end loop;
   end Check_Substitution;
begin
   if Ada.Directories.Exists (Path) then Ada.Directories.Delete_File (Path); end if;
   S.Open (Local, Path, True, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "planning replay fixture opens");
   Quality_Manager.Integrations.Improve.Initialize
     (Adapter, "./bin/qm_adapter_fixture", "improve.toml", "quality.db", "improve.db");
   Check_Interruption (After_Save => False);
   Check_Interruption (After_Save => True);
   Reconcile;
   Assert (Result.Kind = Quality_Manager.Results.Success, "interrupted plan resumed without duplicate work");
   S.List (Local, S.Work_Item_Record, Rows, 10, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success and then Natural (Rows.Length) = 1,
           "one exact remediation exists before replay");
   Work_Id := Rows.First_Element.Entity_Key;
   Check_Replay;
   for Following of State_List'
     ([Quality_Manager.Model.Publishable, Quality_Manager.Model.Publishing, Quality_Manager.Model.Published,
       Quality_Manager.Model.Queued, Quality_Manager.Model.Blocked, Quality_Manager.Model.Needs_Intervention])
   loop
      S.Transition_Work
        (Local, To_String (Work_Id), Previous, Following, "planning-replay:" & Following'Image,
         "actual guarded progress before planning replay", "exact fixture transition", Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "guarded replay fixture transition " & Following'Image);
      Previous := Following;
      Check_Replay;
   end loop;
   Check_Substitution;
   S.Close (Local, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "advanced replay store closes");
   S.Open (Local, Path, False, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "advanced replay store reopens read only");
   declare
      Loaded : S.Schema.Work_Item;
   begin
      S.Decoding.Read_Work (Local, To_String (Work_Id), Loaded, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Loaded.State = Previous,
              "advanced terminal progress survives reopening without reset");
   end;
   S.Close (Local, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "read-only replay store closes");
   declare
      Audit_Path : constant String := Path & ".audit";
      Loaded : S.Schema.Work_Item;
   begin
      if Ada.Directories.Exists (Audit_Path) then Ada.Directories.Delete_File (Audit_Path); end if;
      S.Open (Local, Audit_Path, True, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success, "audit planning store opens");
      Quality_Manager.Integrations.Improve.Initialize
        (Adapter, "./bin/qm_adapter_fixture", "improve.toml", "planning-audit.db", "improve.db");
      Reconcile;
      Assert (Result.Kind = Quality_Manager.Results.Success, "audit plan accepted");
      S.List (Local, S.Work_Item_Record, Rows, 10, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success and then Natural (Rows.Length) = 1, "one audit");
      S.Decoding.Read_Work (Local, To_String (Rows.First_Element.Entity_Key), Loaded, Result);
      Assert (Result.Kind = Quality_Manager.Results.Success
              and then Loaded.State = Quality_Manager.Model.Awaiting_Approval
              and then Index (Loaded.Finding_Identities, "programme-audit-v1:TASK-12E-07:") = 1,
              "audit retains typed evidence and requires approval");
      S.Close (Local, Result);
   end;
   Check_Enrolled (False);
   Check_Enrolled (True);
end Check_Planning_Replay;
