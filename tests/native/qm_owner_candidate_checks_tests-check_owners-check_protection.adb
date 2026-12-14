separate (QM_Owner_Candidate_Checks_Tests.Check_Owners)
procedure Check_Protection is
   package PC renames QM_Protection_Candidate_Checks;
   package R renames Quality_Manager.Protection;
   package Policies renames Quality_Manager.Policies;
   package SI renames Quality_Manager.Integrations.Runner.Source_Inventories;
   Permissions : constant Policies.Policy_Set := Policies.Initial_Maximum;
   Other_Permissions : Policies.Policy_Set := Permissions;
   Grants : R.Approval_Ids := [others => <>];
   Inventories : constant SI.Report := O.Inventories (Report);
   Observed : constant C.Evidence := O.Candidate_Of (Report);
   Decision : R.Decision;
   Protected_Report : PC.Report;
   Runner : Quality_Manager.Integrations.Runner.Adapter;

   procedure Inspect (Label : String; Passes : Boolean; Policy_Set : Policies.Policy_Set := Permissions;
                      Inventory_Program : String := Ada.Command_Line.Argument (3)) is
      Before : constant String := Database_Snapshot;
   begin
      PC.Inspect (Coordinator, Report, Runner, Inventory_Program, Policy_Set, Permissions,
                  Grants, Protected_Report, Result);
      pragma Assert ((Result.Kind = Quality_Manager.Results.Success) = Passes,
                     Label & ": " & Result.Kind'Image & " " & Quality_Manager.Results.Message (Result));
      pragma Assert (PC.Is_Present (Protected_Report) = Passes);
      if Passes then
         pragma Assert (PC.Witness_Of (Protected_Report).Producer = Q.Protection_Evaluator
                        and then PC.Witness_Of (Protected_Report).State = Q.Satisfied
                        and then PC.Witness_Of (Protected_Report).Subject_Digest = C.Qualification_Binding (Observed)
                        and then PC.Witness_Of (Protected_Report).Evidence_Id = Decision.Request_Digest
                        and then PC.Decision_Of (Protected_Report).Approved
                        and then PC.Payload (Protected_Report)'Length > 0);
      else
         pragma Assert (PC.Payload (Protected_Report) = ""
                        and then PC.Witness_Of (Protected_Report).Producer = Q.No_Producer
                        and then PC.Witness_Of (Protected_Report).State = Q.Missing_Evidence);
      end if;
      pragma Assert (Database_Snapshot = Before, Label & " changed a database's bytes or modification time");
      Ada.Text_IO.Put_Line (Label & " PASS");
   end Inspect;
begin
   Quality_Manager.Integrations.Runner.Initialize (Runner, Ada.Command_Line.Argument (2));
   Inspect ("missing exact protection approval", False);
   R.Assess (Work, Observed, SI.Original (Inventories), SI.Proposed (Inventories),
             Permissions, Permissions, Decision, Result);
   Must ("assess actual observed owner protection subject");
   S.Open (Store, Coordinator, True, Result);
   Must ("open component approval store");
   for Action in Policies.Action_Kind loop
      if Decision.Required (Action) then
         declare
            Approval : constant S.Schema.Approval :=
              (Approval_Id => To_Unbounded_String ("component-protection:" & Action'Image),
               Project => Work.Project, Plan_Id => Work.Improve_Plan_Id, Plan_Revision => Work.Improve_Revision,
               Content_Digest => Decision.Request_Digest,
               Authorized_Action => To_Unbounded_String (R.Action_Name (Action)),
               Policy_Digest => Decision.Policy_Digest, Approver => To_Unbounded_String ("operator:component-fixture"),
               Created_At => Now, Expires_At => Now + 600);
         begin
            S.Records.Save (Store, Approval, Result);
            Must ("save explicitly simulated exact operator protection grant");
            Grants (Action) := Approval.Approval_Id;
         end;
      end if;
   end loop;
   S.Close (Store, Result);
   Must ("close component approval store");
   Inspect ("actual observed owner protection", True);
   Inspect ("exact protection observation replay", True);
   Other_Permissions.Permissions (Policies.Review_Unknown_Change) := Policies.Denied;
   Inspect ("substituted protection policy", False, Policy_Set => Other_Permissions);
   Inspect ("failed protection source SDK", False, Inventory_Program => "/usr/bin/false");
   declare
      Known : Boolean;
      Original : constant Natural := Hostkit.Metadata.File_Permission_Bits (Project & "/src/hello.adb", Known);
      Refused : Boolean;
   begin
      pragma Assert (Known);
      pragma Assert (Hostkit.Metadata.Set_Permissions (Project & "/src/hello.adb", 8#751#));
      PC.Inspect (Coordinator, Report, Runner, Ada.Command_Line.Argument (3), Permissions, Permissions,
                  Grants, Protected_Report, Result);
      Refused := Result.Kind /= Quality_Manager.Results.Success and then not PC.Is_Present (Protected_Report);
      pragma Assert (Hostkit.Metadata.Set_Permissions (Project & "/src/hello.adb", Original));
      pragma Assert (Refused, "protection reused owner evidence after exact executable-mask drift");
   end;
   Inspect ("restored exact protection source", True);
end Check_Protection;
