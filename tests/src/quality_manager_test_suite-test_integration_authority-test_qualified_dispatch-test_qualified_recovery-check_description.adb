separate (Quality_Manager_Test_Suite.Test_Integration_Authority.Test_Qualified_Dispatch.Test_Qualified_Recovery)
procedure Check_Description is
   Directory : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-recovery-description-test-");
   Runner : Native.Adapter;
   Draft : Recovery_Contexts.Context;
   File : Ada.Text_IO.File_Type;
   Native_Program : constant String := Ada.Directories.Full_Name ("bin/qm_recovery_native_fixture");

   procedure Describe (Operation : String := To_String (Recovery_Context.Native (RC.Recovery_Operation))) is
   begin
      Quality_Manager.Recovery.Describe_Qualified
        (Local_Store, Runner, To_String (Current.Work_Id), Operation, To_String (Recovery_Context.Recovery_Approval),
         Context.Global_Policy, Context.Project_Policy, Draft, Result);
   end Describe;
begin
   Assert (Directory'Length > 0, "draft recovery description has a private simulated metadata fixture");
   Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Directory & "/expected.json");
   Ada.Text_IO.Put (File, RC.Encode_Request (Recovery_Context.Native));
   Ada.Text_IO.Close (File);
   Native.Initialize (Runner, "/bin/false", Directory);
   Describe;
   Check ("draft recovery requires an explicitly configured read-only SDK adapter", Not_Ready);
   Native.Initialize (Runner, "/bin/false", Directory, Evidence_Executable => Native_Program);
   Describe;
   Check ("capture draft recovery from independent records and supported SDK metadata contract");
   Assert (Recovery_Contexts.Encode (Draft) = Recovery_Contexts.Encode (Recovery_Context),
           "draft resolves all24 original, failure, current authority and separate fence bindings independently");
   S.Read_Recovery_Context
     (Local_Store, To_String (Recovery_Context.Native (RC.Recovery_Operation)), Retained, Result);
   Check ("draft context cannot prepare or grant recovery authority", Not_Found);
   S.Read_Work_Recovery_Context (Local_Store, To_String (Current.Work_Id), Retained, Result);
   Check ("draft context cannot reserve a prepared work recovery", Not_Found);
   Describe (To_String (Context.Native (C.Execution_Operation)));
   Check ("draft refuses aliases of original native operations", Integrity_Error);
   Assert (Length (Draft.Work_Id) = 0, "failed draft description returns no partial context");
   Ada.Directories.Delete_Tree (Directory);
end Check_Description;
