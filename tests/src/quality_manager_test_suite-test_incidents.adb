with Quality_Manager.Incidents.Journal;
with Quality_Manager.Integrations.Observations;

separate (Quality_Manager_Test_Suite)
procedure Test_Incidents (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package I renames Quality_Manager.Incidents;
   package J renames I.Journal;
   package Obs renames Quality_Manager.Integrations.Observations;
   use type I.Incident, I.Cause, I.Routing;
   Dir : constant String := "/tmp/qm-incident-test";
   Parent : constant String := I.Identity ("project");
   Inputs : constant String := I.Identity ("inputs");
   Evidence : constant String := I.Identity ("evidence");
   First, Again, Changed : I.Incident;
   Output : Quality_Manager.Integrations.Processes.Execution_Result :=
     (Started => True, Exit_Status => 1,
      Error_Output => To_Unbounded_String ("alr failed" & ASCII.LF & "FAIL COVERAGE_TEST"), others => <>);
   procedure Expect_Invalid (Bytes : String) is
   begin
      Changed := I.Decode (Bytes);
      Assert (False, "accepted malformed incident");
   exception
      when I.Invalid => null;
   end Expect_Invalid;
begin
   Ada.Directories.Create_Directory (Dir);
   First := J.Load (Dir, Parent);
   Assert (I.Due (First, Parent, Inputs, 1), "new project");
   Assert (I.Classify (Output, Obs.Inspect (Output, False).Kind) = I.Prerequisite_Test, "test failure");
   Output.Error_Output := To_Unbounded_String
     (ASCII.LF & "raised PROGRAM_ERROR : missing coverage object improve-incident_planning" & ASCII.LF);
   Assert (I.Classify (Output, Obs.Inspect (Output, False).Kind) = I.Measurement_Failure,
           "missing gcov notes must not trigger unrelated source edits");
   Changed := I.Observe (First, Parent, Inputs, Evidence, I.Preparation, I.Measurement_Failure, 10);
   Changed := I.Observe (Changed, Parent, Inputs, Evidence, I.Preparation, I.Measurement_Failure, 80);
   Assert (I.Next_Action (Changed) = I.Remeasure, "repeated inventory failures stay with the collector");
   Output.Timed_Out := True;
   Assert (I.Classify (Output, Obs.Inspect (Output, False).Kind) = I.Process_Failure, "transport takes precedence");
   First := I.Observe (First, Parent, Inputs, Evidence, I.Preparation, I.Prerequisite_Test, 10);
   J.Append (Dir, First);
   J.Append (Dir, First);
   Assert (J.Load (Dir, Parent) = First and then I.Next_Action (First) = I.Reproduce, "durable replay");
   Expect_Invalid (I.Encode (First) & "x");
   Expect_Invalid ("0001:x");
   Again := I.Observe (J.Load (Dir, Parent), Parent, Inputs, Evidence, I.Preparation, I.Prerequisite_Test, 80);
   J.Append (Dir, Again);
   J.Propose (Dir, Again, "advisory");
   J.Propose (Dir, Again, "advisory");
   begin
      J.Propose (Dir, Again, "different");
      Assert (False, "proposal rewritten");
   exception
      when I.Invalid => null;
   end;
   Assert (I.Next_Action (Again) = I.Investigate and then Again.Occurrences = 2
           and then not I.Due (Again, Parent, Inputs, 400) and then I.Due (Again, Parent, Inputs, Again.Next_Check)
           and then I.Due (Again, Parent, I.Identity ("new source"), 81), "repeat yields to changed inputs");
   begin
      J.Append (Dir, First);
      Assert (False, "stale writer rewound journal");
   exception
      when I.Invalid => null;
   end;
   Assert (not J.Reported (Dir, Again, Inputs, Evidence), "failure is not a report");
   J.Record_Report (Dir, Parent, Inputs, Evidence);
   Assert (J.Reported (Dir, Again, Inputs, Evidence)
           and then not J.Reported (Dir, Again, I.Identity ("different"), Evidence), "bound report");
   Changed := I.Observe (Again, Parent, Inputs, Evidence, I.Preparation, I.Resource_Wait, 90);
   J.Append (Dir, Changed);
   Assert (Changed.Occurrences = 1 and then I.Next_Action (Changed) = I.Await_Resource
           and then I.Due (Changed, Parent, Inputs, 90), "contention does not consume remediation budget");
   for Reason in I.Health_Refusal .. I.Pending_Notifications loop
      Changed := I.Observe (Changed, Parent, Inputs, Evidence, I.Execution, Reason, 91);
      J.Append (Dir, Changed);
      Assert (J.Load (Dir, Parent) = Changed and then Changed.Occurrences = 1
              and then I.Next_Action (Changed) = I.Reconcile, "distinct health and inbox incidents");
   end loop;
   Ada.Directories.Delete_Tree (Dir);
end Test_Incidents;
