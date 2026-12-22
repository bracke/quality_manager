separate (Quality_Manager_Test_Suite.Test_Release_Qualification)
procedure Check_Reconciliation (Bundle : String := ""; Release : String := "") is
   package P renames Quality_Manager.Integrations.Processes;
   function U (Value : String) return Unbounded_String renames To_Unbounded_String;
   Store_Id : constant String := Quality_Manager.Storage.Identity (Store);
   Copy : constant String := Path & ".restore";
   Job : P.Request;
   Answer : P.Execution_Result;
   procedure Expect (Code : Natural; Marker : String) is
   begin
      P.Execute (Job, Answer);
      Assert (Answer.Started and then not Answer.Timed_Out and then not Answer.Cancelled
              and then not Answer.Output_Exceeded and then Answer.Exit_Status = Code
              and then Ada.Strings.Fixed.Index
                (To_String (Answer.Standard_Output & Answer.Error_Output), Marker) > 0,
              "reconciliation " & Marker & " " & To_String (Answer.Error_Output));
   end Expect;
begin
   Job.Working_Directory := U (Ada.Directories.Containing_Directory (Tool_Fixture));
   Job.Executable := Job.Working_Directory & "/qm_reconcile_release";
   Job.Timeout_Seconds := 30;
   Job.Output_Limit := 4096;
   Job.Arguments := [U (Path), U (Store_Id)];
   Quality_Manager.Storage.Close (Store, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "close release snapshot");
   if Bundle = "" then
      Expect (1, "pending_recovery= 1");
   else
      Ada.Directories.Copy_File (Path, Copy);
      Job.Arguments.Append (U (Copy));
      Expect (0, "matched_records=");
      Ada.Directories.Delete_File (Copy);
      Job.Arguments := [U (Path), U (Store_Id), U (Path)];
      Expect (1, "refused");
      Job.Arguments := [U (Path), U (Store_Id), U (Release), U ("4"), U ("integrated-source"),
                        U ("policy"), U ("toolchain"), U (Bundle), U (String'(1 .. 64 => 'a'))];
      Expect (0, "reconciled= 1");
      Job.Arguments := [U (Path), U (Store_Id), U (Release), U ("4"), U ("integrated-source"),
                        U ("policy"), U ("toolchain"), U (String'(1 .. 64 => 'b')), U (String'(1 .. 64 => 'a'))];
      Expect (1, "refused");
   end if;
   Quality_Manager.Storage.Open (Store, Path, True, Result);
   Assert (Result.Kind = Quality_Manager.Results.Success, "resume release fixture");
end Check_Reconciliation;
