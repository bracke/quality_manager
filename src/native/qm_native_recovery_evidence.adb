with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Model_Runner.Errors;
with Model_Runner.Framework.Configuration_Records;
with Model_Runner.Framework.Integration_Preimages;
with Model_Runner.Framework.Qualified_Integration;
with Model_Runner.Framework.Records;
with Model_Runner.Framework.Stores;
with Model_Runner.Text;

--  Capture complete native recovery evidence through supported public SDK readers, without mutation authority.
procedure QM_Native_Recovery_Evidence is
   package E renames Model_Runner.Errors;
   package R renames Model_Runner.Framework.Records;
   package S renames Model_Runner.Framework.Stores;
   Store : S.Store;
   Status : E.Error_Info;
   Original : Unbounded_String;
   Preimages : Model_Runner.Framework.Integration_Preimages.Descriptor;
   Configuration : R.Item;
   Payload : Unbounded_String := To_Unbounded_String
     ("{""schema_version"":1,""kind"":""native-recovery-evidence-v1""");

   procedure Put (Name, Raw : String) is
   begin
      Append (Payload, ',' & Model_Runner.Text.JSON_Quoted (Name) & ':' & Model_Runner.Text.JSON_Quoted (Raw));
   end Put;

   procedure Fail is
   begin
      S.Close (Store);
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "native recovery evidence unavailable");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (6));
   end Fail;
begin
   if Ada.Command_Line.Argument_Count /= 6 or else Ada.Command_Line.Argument (1) /= "--project"
     or else Ada.Command_Line.Argument (3) /= "--integration-operation"
     or else Ada.Command_Line.Argument (5) /= "--format"
     or else Ada.Command_Line.Argument (6) /= "json" or else Ada.Command_Line.Argument (2)'Length = 0
     or else Ada.Command_Line.Argument (4)'Length not in 1 .. 128
   then
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "usage: qm_native_recovery_evidence --project PATH --integration-operation OP --format json");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (2));
      return;
   end if;
   S.Open_To_Read (Store, Ada.Command_Line.Argument (2), Status);
   if E.Is_Error (Status) then Fail; return; end if;
   Model_Runner.Framework.Qualified_Integration.Read_Authorization
     (Store, Ada.Command_Line.Argument (4), Original, Status);
   if E.Is_Error (Status) then Fail; return; end if;
   Model_Runner.Framework.Integration_Preimages.Read (Store, Ada.Command_Line.Argument (4), Preimages, Status);
   if E.Is_Error (Status) then Fail; return; end if;
   Model_Runner.Framework.Configuration_Records.Read (Store, Configuration, Status);
   if E.Is_Error (Status) then Fail; return; end if;
   Put ("integration_operation", Ada.Command_Line.Argument (4));
   Put ("integration_request", To_String (Original));
   Put ("preimage_sha256", Model_Runner.Framework.Integration_Preimages.Identity (Preimages));
   Put ("configuration", R.Fingerprint_Of (Configuration));
   Put ("issuer", R.Get (Configuration, "scalar.work.qualification_issuer"));
   Put ("verifier_sha256", R.Get (Configuration, "scalar.work.qualification_program_sha256"));
   Append (Payload, '}');
   S.Close (Store);
   if Length (Payload) > 524_288 then Fail; return; end if;
   Ada.Text_IO.Put_Line (To_String (Payload));
exception
   when Constraint_Error | Ada.Directories.Name_Error | Ada.Directories.Use_Error => Fail;
end QM_Native_Recovery_Evidence;
