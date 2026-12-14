with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Model_Runner.Errors;
with Model_Runner.Framework.Candidate_Verification;
with Model_Runner.Framework.Candidates;
with Model_Runner.Framework.Headless_Operations;
with Model_Runner.Framework.Stores;
with Model_Runner.Text;

--  Inspect owner evidence under the native store's ordinary exclusive open/recovery lifecycle.
--  No transaction is staged here. Opening may refresh operational lock metadata or recover earlier owner work;
--  a recovery report that changed native state cannot produce a candidate-check receipt in this invocation.
procedure QM_Native_Candidate_Checks is
   package E renames Model_Runner.Errors;
   package C renames Model_Runner.Framework.Candidates;
   package V renames Model_Runner.Framework.Candidate_Verification;
   package H renames Model_Runner.Framework.Headless_Operations;
   package S renames Model_Runner.Framework.Stores;
   use type H.Operation_View;
   Store : S.Store;
   Recovery : S.Recovery_Report;
   Status : E.Error_Info;
   Candidate : C.Descriptor;
   Report : V.Report;
   Before, After : H.Operation_View;
   Binding : H.Request_Binding;
   Payload : Unbounded_String;

   function Recovery_Changed return Boolean is
     (Recovery.Rolled_Forward /= 0 or else Recovery.Rolled_Back /= 0 or else Recovery.Partials_Removed /= 0
      or else Recovery.Index_Rebuilt or else Length (Recovery.Index_Unread) /= 0);

   function Complete (Value : H.Operation_View) return Boolean is
     (Value.Has_Intent and then Value.Has_Invoking and then Value.Has_Outcome);

   procedure Fail (Step : String) is
   begin
      S.Close (Store);
      Ada.Text_IO.Put_Line
        ("{""schema_version"":1,""kind"":""error"",""code"":"
         & Model_Runner.Text.JSON_Quoted
           (E.Diagnostic_Code (if E.Is_Error (Status) then Status.Code else E.Framework_Integrity_Failed))
         & ",""detail"":" & Model_Runner.Text.JSON_Quoted (Step & ": " & E.Text_Of (Status, "detail")) & '}');
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (6));
   end Fail;

   function Arguments_Valid return Boolean is
   begin
      if Ada.Command_Line.Argument_Count /= 10 then return False; end if;
      return Ada.Command_Line.Argument (1) = "--project" and then Ada.Command_Line.Argument (2)'Length in 1 .. 4_096
        and then Ada.Command_Line.Argument (3) = "--candidate" and then Ada.Command_Line.Argument (4)'Length = 64
        and then (for all Byte of Ada.Command_Line.Argument (4) => Byte in '0' .. '9' | 'a' .. 'f')
        and then Ada.Command_Line.Argument (5) = "--verification"
        and then Ada.Command_Line.Argument (6)'Length in 1 .. 128 and then S.Is_Name (Ada.Command_Line.Argument (6))
        and then Ada.Command_Line.Argument (7) = "--operation"
        and then Ada.Command_Line.Argument (8)'Length in 1 .. 128 and then S.Is_Name (Ada.Command_Line.Argument (8))
        and then Ada.Command_Line.Argument (9) = "--format" and then Ada.Command_Line.Argument (10) = "json";
   end Arguments_Valid;

   procedure Put (Name, Raw : String) is
   begin
      Append (Payload, ',' & Model_Runner.Text.JSON_Quoted (Name) & ':' & Model_Runner.Text.JSON_Quoted (Raw));
   end Put;

   function Read_Operation return Boolean is
   begin
      H.Read (Store, Ada.Command_Line.Argument (8), Before, Status);
      if E.Is_Error (Status) or else not Complete (Before) then return False; end if;
      H.Decode_Request (To_String (Before.Request_Text), Binding, Status);
      return E.Is_Ok (Status) and then Binding.Operation_Id = Ada.Command_Line.Argument (8)
        and then To_String (Binding.Project_Directory) = Ada.Directories.Full_Name (Ada.Command_Line.Argument (2));
   end Read_Operation;
begin
   if not Arguments_Valid then
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "usage: qm_native_candidate_checks --project PATH --candidate SHA256 --verification ID --operation ID"
         & " --format json");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (2));
      return;
   end if;
   S.Open (Store, Ada.Command_Line.Argument (2), Recovery, Status);
   if E.Is_Error (Status) then Fail ("open native project"); return; end if;
   if Recovery_Changed then Fail ("native recovery changed state"); return; end if;
   if not Read_Operation then Fail ("read complete ended operation and project binding"); return; end if;
   C.Read (Store, Ada.Command_Line.Argument (4), Candidate, Status);
   if E.Is_Error (Status) then Fail ("read sealed native candidate"); return; end if;
   declare
      Execution : constant C.Execution := C.Execution_Of (Candidate);
   begin
      if Execution.Project_Id /= Binding.Project_Identity or else Execution.Task_Id /= Binding.Task_Id then
         Fail ("candidate operation binding"); return;
      end if;
   end;
   V.Inspect (Store, Candidate, Ada.Command_Line.Argument (6), Report, Status);
   if E.Is_Error (Status) then Fail ("inspect independent native verification"); return; end if;
   H.Read (Store, Ada.Command_Line.Argument (8), After, Status);
   if E.Is_Error (Status) or else not Complete (After) or else Before /= After
   then Fail ("native operation changed during inspection"); return; end if;
   Payload := To_Unbounded_String
     ("{""schema_version"":1,""kind"":""native-candidate-verification-evidence-v1""");
   Put ("candidate_id", C.Identity (Candidate));
   Put ("verification_id", Ada.Command_Line.Argument (6));
   Put ("operation_id", Ada.Command_Line.Argument (8));
   Put ("receipt_sha256", V.Identity (Report));
   Put ("receipt", V.Encoded (Report));
   Put ("operation_outcome", To_String (Before.Outcome));
   Append (Payload, '}');
   S.Close (Store);
   if Length (Payload) > 524_288 then Fail ("native evidence exceeds budget"); return; end if;
   Ada.Text_IO.Put_Line (To_String (Payload));
exception
   when Constraint_Error | Ada.Directories.Name_Error | Ada.Directories.Use_Error =>
      Fail ("native evidence unreadable");
end QM_Native_Candidate_Checks;
