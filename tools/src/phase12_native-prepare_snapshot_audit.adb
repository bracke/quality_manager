separate (Phase12_Native)
procedure Prepare_Snapshot_Audit is
   Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
   Proof : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
   Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
   Definition : constant String := Snapshot_Profile_Definition;
   Owner_Definition : constant String := Snapshot_Profile_Definition (Owner_Only => True);
   Checked : Phase12_Snapshot.Binding;
   Current : F.Records.Item;
   Values, Changes : F.Configurations.Value_Maps.Map;
   Planned : F.Configurations.Change_Plan;
   Revision : Natural;
   Change : F.Stores.Transaction;
   Fields : F.Tasks.Field_Map;
   Selected : Unbounded_String;

   procedure Prerequisites is
      Task_Definition : F.Records.Item;
      Seen : Sets.Set;
   begin
      Selected := Null_Unbounded_String;
      for Id of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Id, Task_Definition, Status);
         Must ("read snapshot prerequisite identity");
         if Task_Field (Task_Definition, "phase12_id") = Snapshot_Id
           and then F.Tasks.State_Of (Native, Id) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "snapshot task identity is ambiguous");
            Selected := To_Unbounded_String (Id);
            Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Snapshot_Kind,
                   "snapshot admission cannot replace an unrelated task kind");
            Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length = 1,
                   "snapshot audit must retain the completed native A16 prerequisite");
            for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
               Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                      "snapshot audit waits for an incomplete native A16 audit");
               declare
                  Definition : F.Records.Item;
               begin
                  F.Tasks.Definition (Native, Dependency, Definition, Status);
                  Must ("read exact snapshot prerequisite component");
                  Check (Task_Field (Definition, "phase12_id") = Safety_Id
                         and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                         "snapshot prerequisite is not the unique native A16 audit");
                  Check (Dependency = "TASK-019"
                         and then F.Records.Get (Definition, "kind") = Safety_Kind
                         and then F.Tasks.Gate_Names (Native, Safety_Kind).Length = 7,
                         "snapshot prerequisite requires the exact seven-gate native A16 audit");
                  declare
                     Runtime, Invocation : F.Records.Item;
                  begin
                     F.Stores.Read (Native, F.Tasks_Area, Dependency & ".state", Runtime, Status);
                     Must ("read exact completed A16 generation");
                     F.Stores.Read (Native, F.Invocations_Area, "INV-000022", Invocation, Status);
                     Must ("read actual prerequisite model invocation");
                     Check (F.Records.Get (Runtime, "generation") = "1"
                            and then F.Records.Get (Runtime, "changed_files") = Safety_Document
                            and then F.Records.Get (Invocation, "schema_id") = "model.invocation"
                            and then F.Records.Get (Invocation, "task") = Dependency
                            and then F.Records.Get (Invocation, "generation") = "1"
                            and then F.Records.Get (Invocation, "state") = "completed"
                            and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result"),
                            "snapshot prerequisite differs from retained actual native A16 work");
                  end;
                  Seen.Insert (Task_Field (Definition, "phase12_id"));
               end;
            end loop;
         end if;
      end loop;
      Check (To_String (Selected) = "TASK-027", "wrong native snapshot task");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
             "snapshot admission requires an idle unexecuted task");
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
      Must ("read unexecuted snapshot generation");
      Check (F.Records.Get (Task_Definition, "generation") = "0",
             "snapshot admission cannot reset an execution generation");
   end Prerequisites;

   procedure Existing_Authority is
   begin
      F.Configurations.Read (Native, Current, Status);
      Must ("read existing snapshot admission authority");
      Check_Config_Authority (Current);
      Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
             and then F.Records.Get (Current, "scalar.work.model") = Model,
             "snapshot admission requires unchanged generic write denial and the qualified model");
      Check (Snapshot_Profile_Definition = Definition,
             "snapshot admission differs from the prequalified producer binding");
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
            Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
         begin
            Check (not F.Records.Has (Current, Name)
                   or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                   "snapshot audit configuration conflict: " & Name);
         end;
      end loop;
   end Existing_Authority;

   procedure Apply is
   begin
      if Changes.Is_Empty then return; end if;
      F.Configurations.Plan_Change (Native, Changes, Planned, Status);
      Must ("plan bounded snapshot configuration");
      F.Configurations.Reconfigure (Native, Planned, Revision, Status);
      Must ("record bounded snapshot configuration");
      Changes.Clear;
      F.Configurations.Read (Native, Current, Status);
      Must ("read prepared snapshot configuration");
   end Apply;
begin
   Check (Root = Ada.Directories.Current_Directory, "snapshot preparation must run in its programme root");
   Check (Proof = Root & "/" & Snapshot_Proof, "snapshot proof must use its protected programme path");
   Check (Ada.Directories.Exists (Model), "qualified snapshot audit model is absent");
   Validate (Ada.Command_Line.Argument (2));
   Check (not Ada.Directories.Exists (Snapshot_Document), "snapshot audit document already exists");
   F.Stores.Open_To_Read (Native, Root, Status);
   Must ("open read-only snapshot admission preflight");
   Prerequisites;
   F.Configurations.Read (Native, Current, Status);
   Must ("read snapshot admission kind contract");
   Values.Include ("task_kind." & Snapshot_Kind, F.Records.Get (Current, "task_kind.phase12_program"));
   Values.Include ("profile." & Snapshot_Kind, Definition);
   Values.Include ("profile.phase12_snapshot_owner_frozen", Owner_Definition);
   Values.Include ("scalar.task.profile." & Snapshot_Kind, Snapshot_Kind);
   Values.Include ("scalar.task.max_seconds." & Snapshot_Kind, "1200");
   Values.Include ("map.model." & Snapshot_Kind, "context=16384,reserve=8192,overhead=4096,tools=true");
   Values.Include ("set.task.gates." & Snapshot_Kind, Programme_Gates);
   Values.Include ("scalar.task.isolation." & Snapshot_Kind, "project");
   Values.Include ("map.permission.kind." & Snapshot_Kind & ".write_source",
                   "roots=" & Snapshot_Document);
   Values.Include ("map.permission.kind." & Snapshot_Kind & ".read_source",
                   "roots=" & Snapshot_Document & "|" & Snapshot_Proof);
   Values.Include ("map.permission.kind." & Snapshot_Kind & ".run_tests", "profiles=" & Snapshot_Kind);
   for Capability of F.Name_Lists.Vector'
     (["read_specs", "write_specs", "run_build", "run_static_analysis", "execute_external_process",
       "create_children",
       "request_integration", "use_network"])
   loop
      Values.Include ("map.permission.kind." & Snapshot_Kind & "." & Capability, "off");
   end loop;
   Existing_Authority;
   F.Stores.Close (Native);
   Checked := Phase12_Snapshot.Verify (Proof);
   Check (Length (Checked.Revision) = 40, "qualified snapshot owner revision is absent");
   declare
      Recovery : F.Stores.Recovery_Report;
      Evidence : Unbounded_String;
      Passed : Boolean;
   begin
      F.Stores.Open (Native, Root, Recovery, Status);
      Must ("open independently checked snapshot owner context");
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "profile.phase12_snapshot_owner_frozen") then
         Changes.Include ("profile.phase12_snapshot_owner_frozen", Owner_Definition);
         if not F.Lines_Of (F.Records.Get (Current, "list.verification.full"))
           .Contains ("phase12_snapshot_owner_frozen")
         then
            Changes.Include ("list.verification.full",
                             F.Records.Get (Current, "list.verification.full")
                             & ASCII.LF & "phase12_snapshot_owner_frozen");
         end if;
         Apply;
      end if;
      Change := F.Stores.No_Changes;
      F.Verification.Run_Profile
        (Native, Change, "phase12_snapshot_owner_frozen", "", Evidence, Passed, Status);
      Must ("independently verify qualified snapshot owner receipt");
      F.Stores.Commit (Native, Change, Status);
      Must ("retain independent snapshot owner verification");
      Check (Passed, "qualified snapshot owner verification failed: " & To_String (Evidence));
      F.Stores.Close (Native);
   end;
   Open_Project (Root, Ada.Command_Line.Argument (4));
   Register;
   Prerequisites;
   Existing_Authority;
   if not F.Records.Has (Current, "task_kind." & Snapshot_Kind) then
      Changes.Include ("task_kind." & Snapshot_Kind, Values ("task_kind." & Snapshot_Kind));
      Apply;
   end if;
   if not F.Records.Has (Current, "profile." & Snapshot_Kind) then
      Changes.Include ("profile." & Snapshot_Kind, Definition);
   end if;
   if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Snapshot_Kind) then
      Changes.Include ("list.verification.full",
                       F.Records.Get (Current, "list.verification.full") & ASCII.LF & Snapshot_Kind);
   end if;
   Apply;
   for Cursor in Values.Iterate loop
      declare
         Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
      begin
         if not F.Records.Has (Current, Name) then
            Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
         end if;
      end;
   end loop;
   Apply;
   Check_Snapshot_Authority (Current);
   Snapshot_Input (Fields);
   Fields.Include
     ("notes", "Read only the proof once. Create the missing audit directly with write_file. "
      & "Do not inspect source, binaries, earlier audits or directories. Create the expected missing audit "
      & "without trying to read it first. Write only " & Snapshot_Document & ". Read "
      & Snapshot_Proof & " directly. Begin with this exact standalone binding line: "
      & Phase12_Snapshot.Binding_Line & ASCII.LF
      & "Include a table with all five owner names, full revisions, full manifest SHA-256 values and coverage "
      & "fractions from the proof. Include coordinator source fingerprint " & To_String (Checked.Source_Fingerprint)
      & ". Explain how read-only guards exclude writers throughout collection, why Summary reads through "
      & "Ada Quality, and how failed acquisition releases earlier guards. Distinguish persistent UUIDs from "
      & "revision digests. Explain unresolved journal refusal. Distinguish real process probes from simulated "
      & "operations. This is a read-only document audit. The tests "
      & "supply no production project, remediation or scheduled-day credit. Do not start models, native tasks "
      & "or services. Do not edit proof, source, tests, configuration or native state, run manual verification, "
      & "send notifications or request integration. The independent harness captures the actual document work "
      & "and retains all seven native completion gates. After write_file succeeds, send a separate final answer "
      & "with these three fields, each on its own line: status: done; summary: one line on the audit; "
      & "changed_files: docs/phase12/native-snapshot-audit.md. Use exactly one status field in that "
      & "final answer. Keep the final answer separate from the audit file contents.");
   Change := F.Stores.No_Changes;
   F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
   Must ("bind snapshot audit to independently qualified evidence");
   if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
      F.Tasks.Move (Native, Change, To_String (Selected), "accepted",
                    "qualified bounded snapshot receipt audit",
                    Status => Status, Actor => F.Transitions.User);
      Must ("accept independently qualified snapshot audit");
   end if;
   F.Stores.Commit (Native, Change, Status);
   Must ("commit snapshot audit definition and acceptance together");
   Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded snapshot audit is not natively ready");
   Check_Consistency;
   Ada.Text_IO.Put_Line ("snapshot audit ready: " & To_String (Selected) & "; seven native gates retained");
   F.Stores.Close (Native);
end Prepare_Snapshot_Audit;
