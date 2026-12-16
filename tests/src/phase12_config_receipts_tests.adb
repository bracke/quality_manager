with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Phase12_Config;
with Quality_Manager.Release_Policy;

procedure Phase12_Config_Receipts_Tests is
   package D renames Jsonlib.Documents;
   use type AUnit.Status;
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Fixture);
   Proof : constant String := "docs/phase12/production-config-proof.json";
   function Read (Path : String) return String renames Quality_Manager.Release_Policy.Read_Regular_File;
   Original : constant String := Read (Proof);
   Source_Path : constant String := "src/quality_manager-config.ads";
   Source_Original : constant String := Read (Source_Path);
   Doc : D.Document;
   Error : Jsonlib.Errors.Error_Info;

   procedure Write (Path, Value : String) is
      package IO renames Ada.Streams.Stream_IO;
      File : IO.File_Type;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (Value'Length));
   begin
      for Index in Value'Range loop
         Buffer (Ada.Streams.Stream_Element_Offset (Index - Value'First + 1)) :=
           Ada.Streams.Stream_Element (Character'Pos (Value (Index)));
      end loop;
      IO.Create (File, IO.Out_File, Path);
      IO.Write (File, Buffer);
      IO.Close (File);
      Assert (Read (Path) = Value, "test writes must preserve exact bytes without implicit newline changes");
   end Write;

   procedure Fresh is
   begin
      Jsonlib.Parsers.Parse (Original, Doc, Error);
      Assert (not Jsonlib.Errors.Failed (Error), "permanent qualified compact proof parses");
   end Fresh;

   function Parent (Group : String) return D.Node is
     (if Group = "" then Doc.Root else Doc.Member (Doc.Root, Group));

   procedure Refuse (Encoded : String) is
      Rejected : Boolean := False;
      Changed_SHA256 : constant String := GNAT.SHA256.Digest (Encoded);
   begin
      Write (Proof, Encoded);
      Assert (GNAT.SHA256.Digest (Read (Proof)) = Changed_SHA256,
              "semantic mutant must use its updated, byte-verified digest");
      begin
         declare
            Checked : constant Phase12_Config.Binding := Phase12_Config.Verify (Proof, Changed_SHA256);
            pragma Unreferenced (Checked);
         begin
            null;
         end;
      exception
         when E : Constraint_Error =>
            Rejected := Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (E), "B01") > 0;
      end;
      Write (Proof, Original);
      Assert (Rejected, "semantic owner-evidence substitution was accepted");
   end Refuse;

   procedure Change (Group, Key, Value : String) is
   begin
      Fresh;
      Doc.Set_Member (Parent (Group), Key, Doc.New_String (Value));
      Refuse (Jsonlib.Serializers.To_String (Doc));
   end Change;

   procedure Change_Number (Group, Key : String; Value : Long_Long_Integer) is
   begin
      Fresh;
      Doc.Set_Member (Parent (Group), Key, Doc.New_Integer (Value));
      Refuse (Jsonlib.Serializers.To_String (Doc));
   end Change_Number;

   procedure Check_Receipt (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Checked : Phase12_Config.Binding;
      Rejected : Boolean;
   begin
      Checked := Phase12_Config.Verify (Proof, GNAT.SHA256.Digest (Original));
      Assert (To_String (Checked.Revision) = "a5dc99aca46c547b037497b694d345d123ff6a92"
              and then To_String (Checked.Source_Fingerprint) = "9249526cdd605b90",
              "exact independently qualified owner receipt is accepted");
      Refuse ("{}");
      Refuse ("{""schema_version"":1,""schema_version"":1}");
      Refuse ("[]");
      Change_Number ("", "schema_version", 2);
      Change ("", "kind", "phase12-baseline-proof");
      Change ("", "task", "TASK-12B-02");
      Change ("", "owner", "model_runner");
      Change ("", "qualified_revision", [1 .. 40 => '0']);
      Change ("", "artifact_root", "/tmp/unqualified-owner-evidence");
      Change ("", "manifest_sha256", [1 .. 64 => '0']);
      Change ("", "source_archive_sha256", [1 .. 64 => '0']);
      Change ("", "production_sources_sha256", [1 .. 64 => '0']);
      Change ("", "receipt_sha256", [1 .. 64 => '0']);
      Change ("", "coverage_sha256", [1 .. 64 => '0']);
      Change_Number ("coverage", "covered", Long_Long_Integer'Last);
      Change_Number ("coverage", "covered", 1);
      Change_Number ("coverage", "total", 0);
      Change_Number ("coverage", "sources", 191);
      Change ("coverage", "source_fingerprint", "0000000000000000");
      Change ("coverage", "toolchain_fingerprint", "0000000000000000");
      Fresh;
      Doc.Set_Member (Parent ("coverage"), "complete", Doc.New_Boolean (False));
      Refuse (Jsonlib.Serializers.To_String (Doc));
      Fresh;
      Doc.Set_Member (Doc.Root, "production_credit", Doc.New_Boolean (True));
      Refuse (Jsonlib.Serializers.To_String (Doc));
      Fresh;
      Doc.Insert (Doc.Root, "native_task_completed", Doc.New_Boolean (True));
      Refuse (Jsonlib.Serializers.To_String (Doc));
      Change_Number ("native_safety", "generation", 0);
      Change ("native_safety", "task", "TASK-12A-15");
      Change ("native_safety", "invocation", "INV-000021");
      Change ("native_safety", "native_id", "TASK-018");
      Change ("native_safety", "audit_sha256", [1 .. 64 => '0']);
      Change ("native_safety", "history_manifest_sha256", [1 .. 64 => '0']);
      Write (Source_Path, Source_Original & ASCII.LF);
      Rejected := False;
      begin
         declare
            Unexpected : constant Phase12_Config.Binding :=
              Phase12_Config.Verify (Proof, GNAT.SHA256.Digest (Original));
            pragma Unreferenced (Unexpected);
         begin
            null;
         end;
      exception
         when E : Constraint_Error =>
            Rejected := Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (E), "B01") > 0;
      end;
      Write (Source_Path, Source_Original);
      Assert (Rejected, "current source substitution was accepted");
      Rejected := False;
      begin
         declare
            Unexpected : constant Phase12_Config.Binding := Phase12_Config.Verify (Proof, [1 .. 64 => '0']);
            pragma Unreferenced (Unexpected);
         begin
            null;
         end;
      exception
         when E : Constraint_Error =>
            Rejected := Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (E), "B01") > 0;
      end;
      Assert (Rejected, "frozen proof hash mismatch was accepted");
      Assert (Read (Proof) = Original and then Read (Source_Path) = Source_Original,
              "all negative evidence and source trials preserve original bytes");
   end Check_Receipt;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (Caller.Create ("qualified B01 source and evidence substitution refusals", Check_Receipt'Access));
      return Result;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Execute (Reporter) = AUnit.Failure then Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure); end if;
end Phase12_Config_Receipts_Tests;
