separate (Quality_Manager_Test_Suite.Test_Integration_Authority)
procedure Test_Qualified_Dispatch is
   package Native renames Quality_Manager.Integrations.Runner;
   use type Native.Verification_State;
   Fixture_Program : constant String := Ada.Directories.Full_Name ("bin/qm_qualified_native_fixture");
   procedure Test_Qualified_Recovery
     (Local_Store : in out S.Store; Current : in out Quality_Manager.Candidates.Evidence) is separate;

   procedure Write (Path, Value : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put (File, Value);
      Ada.Text_IO.Close (File);
   end Write;

   function Read (Path : String) return String is
      File : Ada.Text_IO.File_Type;
      Value : Unbounded_String;
   begin
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (File) loop Append (Value, Ada.Text_IO.Get_Line (File)); end loop;
      Ada.Text_IO.Close (File);
      return To_String (Value);
   end Read;

   function Native_Mode (Lose_Response, Failed_Verification : Boolean) return String is
     (if Lose_Response and then Failed_Verification then "failure-response-loss"
      elsif Lose_Response then "response-loss"
      elsif Failed_Verification then "verification-failed" else "normal");

   procedure Exercise (Lose_Response : Boolean; Failed_Verification : Boolean := False) is
      Directory : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-qualified-dispatch-test-");
      Local_Store : S.Store;
      Runner : Native.Adapter;
      Outcome : Native.Qualified_Outcome;
      Current : Quality_Manager.Candidates.Evidence;
      Historical, Original_Outcome : Unbounded_String;
      Changed_Context : Contexts.Context := Context;
      Op : constant String := To_String (Context.Native (C.Integration_Operation));
      function Store_Fence return Boolean is
      begin
         S.Read (Local_Store, To_String (Context.Work_Id), Row, Result);
         return Result.Kind = Success;
      end Store_Fence;
      procedure Check_Failed_Application is
      begin
         Check ("native verification failure remains negative", Negative_Result);
         Assert (Outcome.Verification = Native.Failed_Verification,
                 "independent native failure remains visible");
         S.Read_Candidate (Local_Store, To_String (Context.Work_Id), Current, Result);
         Check ("failed native application retains candidate evidence");
         Assert (To_String (Current.Integration_Operation) = Op
                 and then To_String (Current.Integrated_Native_Source) = "native-integrated-source"
                 and then Length (Current.Final_Verification) = 0,
                 "failed native application preserves provenance without inventing independent verification");
         S.Read (Local_Store, To_String (Context.Work_Id), Row, Result);
         Check ("read failed native application state");
         Assert (To_String (Row.State) = Needs_Intervention'Image,
                 "native verification failure stops automatic integration scheduling");
         S.Read_Integration_Outcome (Local_Store, Op, Original_Outcome, Result);
         Check ("retain exact failed native outcome");
         Write (Directory & "/developer.txt", "later unrelated developer bytes");
         S.Close (Local_Store, Result);
         Check ("close failed application before process restart");
         S.Open (Local_Store, Directory & "/coordinator.database", True, Result);
         Check ("reopen failed application before historical replay");
         Native.Initialize (Runner, "/bin/false", Directory);
         Quality_Manager.Dispatch.Integrate_Qualified (Local_Store, Runner, Context, Now + 1_000, Outcome, Result);
         Check ("expired failed application replays its negative receipt without invoking native", Negative_Result);
         Assert (Outcome.Verification = Native.Failed_Verification
                 and then Read (Directory & "/developer.txt") = "later unrelated developer bytes",
                 "failed replay preserves failure and unrelated state");
         S.Read_Integration_Outcome (Local_Store, Op, Historical, Result);
         Check ("read failed application receipt after replay");
         Assert (Historical = Original_Outcome, "failed application receipt remains immutable");
         S.Close (Local_Store, Result);
         Check ("close failed native application fixture");
      end Check_Failed_Application;
   begin
      Assert (Directory'Length > 0, "qualified dispatch creates a private fixture directory");
      --  A closed test database copy is a component fixture, never a production backup qualification.
      Ada.Directories.Copy_File (Path, Directory & "/coordinator.database");
      Write (Directory & "/context.json", Contexts.Encode (Context));
      Write (Directory & "/database.txt", Directory & "/coordinator.database");
      Write (Directory & "/mode.txt", "legacy-only");
      S.Open (Local_Store, Directory & "/coordinator.database", True, Result);
      Check ("open isolated dispatch fixture");
      Native.Initialize (Runner, Fixture_Program, Directory);
      Quality_Manager.Dispatch.Integrate_Qualified (Local_Store, Runner, Context, Now, Outcome, Result);
      Check ("qualified adapter rejects missing capability", Incompatible_Contract);
      Assert (not Ada.Directories.Exists (Directory & "/applied.txt")
              and then not Ada.Directories.Exists (Directory & "/legacy-called.txt"),
              "missing qualified capability cannot fall back to legacy integration");
      Changed_Context.Native (C.Project) := To_Unbounded_String ("substituted-project");
      Quality_Manager.Dispatch.Integrate_Qualified (Local_Store, Runner, Changed_Context, Now, Outcome, Result);
      Check ("journal rejects substituted complete native evidence", Integrity_Error);
      Assert (not Ada.Directories.Exists (Directory & "/applied.txt"), "substitution preserves fixture state");
      Quality_Manager.Integrations.Processes.Set_Fence (Store_Fence'Unrestricted_Access);
      Quality_Manager.Dispatch.Integrate_Qualified (Local_Store, Runner, Context, Now, Outcome, Result);
      Quality_Manager.Integrations.Processes.Set_Fence (null);
      Check ("reentrant fence monitor is refused before database handoff", Incompatible_Contract);
      Assert (not Ada.Directories.Exists (Directory & "/applied.txt"), "unsupported fence cannot apply source");
      Write (Directory & "/mode.txt", Native_Mode (Lose_Response, Failed_Verification));
      Quality_Manager.Dispatch.Integrate_Qualified (Local_Store, Runner, Context, Now, Outcome, Result);
      if Lose_Response then
         Assert (Result.Kind /= Success and then Ada.Directories.Exists (Directory & "/applied.txt"),
                 "lost response follows exactly one simulated native application");
         S.Read_Integration_Outcome (Local_Store, Op, Historical, Result);
         Check ("response loss does not invent a coordinator outcome", Not_Found);
         Quality_Manager.Dispatch.Integrate_Qualified (Local_Store, Runner, Context, Now, Outcome, Result);
      end if;
      if Failed_Verification then
         Check_Failed_Application;
         return;
      end if;
      Check ("qualified dispatch retains exact native outcome");
      Assert (Outcome.Verification = Native.Unavailable_Verification
              and then To_String (Outcome.Snapshot.Workspace_State) = "integrated",
              "application success preserves explicit unavailable final verification");
      S.Read_Candidate (Local_Store, To_String (Context.Work_Id), Current, Result);
      Check ("read application progress");
      Assert (To_String (Current.Integration_Operation) = Op
              and then To_String (Current.Integrated_Native_Source) = "native-integrated-source"
              and then Length (Current.Final_Verification) = 0,
              "applied candidate retains provenance without invented registered-source verification");
      S.Read (Local_Store, To_String (Context.Work_Id), Row, Result);
      Check ("read post-application work");
      Assert (To_String (Row.State) = Awaiting_Assessment'Image, "application requires fresh independent assessment");
      S.Read_Integration_Outcome (Local_Store, Op, Original_Outcome, Result);
      Check ("read immutable native outcome");
      S.Record_Integration_Outcome (Local_Store, Op, To_String (Original_Outcome), Result);
      Check ("exact outcome replay is immutable");
      Write (Directory & "/developer.txt", "later unrelated developer bytes");
      Quality_Manager.Dispatch.Integrate_Qualified (Local_Store, Runner, Context, Now + 1_000, Outcome, Result);
      Check ("completed dispatch reads historical outcome after authority expiry");
      Assert (Read (Directory & "/developer.txt") = "later unrelated developer bytes"
              and then Read (Directory & "/applied.txt") = "one explicitly simulated native application"
              and then not Ada.Directories.Exists (Directory & "/legacy-called.txt"),
              "immutable replay cannot reapply or disturb later unrelated state");
      S.Read_Integration_Outcome (Local_Store, Op, Historical, Result);
      Check ("replay keeps original native response");
      Assert (Historical = Original_Outcome, "original application receipt remains byte-identical");
      if not Lose_Response then Test_Qualified_Recovery (Local_Store, Current); end if;
      S.Close (Local_Store, Result);
      Check ("close isolated dispatch fixture");
   end Exercise;
begin
   S.Close (Store, Result);
   Check ("close authority fixture before coherent test copy");
   Exercise (False);
   Exercise (True);
   Exercise (False, Failed_Verification => True);
   Exercise (True, Failed_Verification => True);
   S.Open (Store, Path, True, Result);
   Check ("reopen original authority fixture after isolated dispatch tests");
end Test_Qualified_Dispatch;
