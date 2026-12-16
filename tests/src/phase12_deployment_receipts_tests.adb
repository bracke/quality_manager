with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with AUnit;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Options;
with AUnit.Test_Filters;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Phase12_Deployment;
with Model_Runner.Framework;
with Quality_Manager.Release_Policy;

procedure Phase12_Deployment_Receipts_Tests is
   package D renames Jsonlib.Documents;
   use type AUnit.Status;
   type Fixture is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Fixture);
   Proof : constant String := "docs/phase12/deployment-inspection-proof.json";
   function Read (Path : String) return String renames Quality_Manager.Release_Policy.Read_Regular_File;
   Original : constant String := Read (Proof);
   Source_Path : constant String := "src/quality_manager-deployment.ads";
   Source_Original : constant String := Read (Source_Path);
   Helper_Path : constant String := "tools/src/qm_improve_state_identity.adb";
   Helper_Original : constant String := Read (Helper_Path);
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
            Checked : constant Phase12_Deployment.Binding := Phase12_Deployment.Verify (Proof, Changed_SHA256);
            pragma Unreferenced (Checked);
         begin
            null;
         end;
      exception
         when E : Constraint_Error =>
            Rejected := Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (E), "B02") > 0;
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
      Checked : Phase12_Deployment.Binding;
      Rejected : Boolean;
   begin
      Checked := Phase12_Deployment.Verify (Proof, GNAT.SHA256.Digest (Original));
      Assert (To_String (Checked.Revision) = "d04a5e5e26cfc4fdac667a7734e513fe84d1192d"
              and then To_String (Checked.Source_Fingerprint) = "8cad78aaa671a12c",
              "exact independently qualified owner receipt is accepted");
      Refuse ("{}");
      Refuse ("{""schema_version"":1,""schema_version"":1}");
      Refuse ("[]");
      Change_Number ("", "schema_version", 2);
      Change ("", "kind", "phase12-baseline-proof");
      Change ("", "task", "TASK-12B-03");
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
      Change_Number ("coverage", "sources", 196);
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
      Change_Number ("native_config", "generation", 0);
      Change ("native_config", "task", "TASK-12A-16");
      Change ("native_config", "invocation", "INV-000022");
      Change ("native_config", "native_id", "TASK-019");
      Change ("native_config", "audit_sha256", [1 .. 64 => '0']);
      Change ("native_config", "history_manifest_sha256", [1 .. 64 => '0']);
      Write (Source_Path, Source_Original & ASCII.LF);
      Rejected := False;
      begin
         declare
            Unexpected : constant Phase12_Deployment.Binding :=
              Phase12_Deployment.Verify (Proof, GNAT.SHA256.Digest (Original));
            pragma Unreferenced (Unexpected);
         begin
            null;
         end;
      exception
         when E : Constraint_Error =>
            Rejected := Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (E), "B02") > 0;
      end;
      Write (Source_Path, Source_Original);
      Assert (Rejected, "current source substitution was accepted");
      Write (Helper_Path, Helper_Original & ASCII.LF);
      Rejected := False;
      begin
         declare
            Unexpected : constant Phase12_Deployment.Binding :=
              Phase12_Deployment.Verify (Proof, GNAT.SHA256.Digest (Original));
            pragma Unreferenced (Unexpected);
         begin
            null;
         end;
      exception
         when E : Constraint_Error =>
            Rejected := Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (E), "B02") > 0;
      end;
      Write (Helper_Path, Helper_Original);
      Assert (Rejected, "optional production identity helper source substitution was accepted");
      Rejected := False;
      begin
         declare
            Unexpected : constant Phase12_Deployment.Binding := Phase12_Deployment.Verify (Proof, [1 .. 64 => '0']);
            pragma Unreferenced (Unexpected);
         begin
            null;
         end;
      exception
         when E : Constraint_Error =>
            Rejected := Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (E), "B02") > 0;
      end;
      Assert (Rejected, "frozen proof hash mismatch was accepted");
      Assert (Read (Proof) = Original and then Read (Source_Path) = Source_Original
              and then Read (Helper_Path) = Helper_Original,
              "all negative evidence and source trials preserve original bytes");
   end Check_Receipt;

   procedure Check_Prose_Case (Item : in out Fixture) is
      pragma Unreferenced (Item);
      Audit : constant String := "docs/phase12/deployment-inspection-audit.md";
      Bound_Text : constant String :=
        "d04a5e5e26cfc4fdac667a7734e513fe84d1192d "
        & "4733ee08e01406b7836bd6951dc90a75d8897f4ed5c8f436b0ba16afdf4a46b4 "
        & "8cad78aaa671a12c TASK-12B-02 TASK-12B-01 INV-000023 15184/16671 SHA-256 UUID 197 "
        & "production_credit=false activation_authorized=false ";
      Rejected : Boolean := False;
   begin
      for Prose of Model_Runner.Framework.Name_Lists.Vector'
        (["read-only simulated real", "Read-only Simulated Real", "READ-ONLY SIMULATED REAL"])
      loop
         Write (Audit, Bound_Text & Prose);
         Phase12_Deployment.Verify_Audit (Proof, GNAT.SHA256.Digest (Original));
      end loop;
      Write (Audit, Bound_Text (Bound_Text'First + 1 .. Bound_Text'Last) & "read-only simulated real");
      begin
         Phase12_Deployment.Verify_Audit (Proof, GNAT.SHA256.Digest (Original));
      exception
         when E : Constraint_Error =>
            Rejected := Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (E), "B02") > 0;
      end;
      Assert (Rejected, "prose normalization must never loosen exact owner revision bindings");
      Write (Audit, Bound_Text & "read-only real");
      Rejected := False;
      begin
         Phase12_Deployment.Verify_Audit (Proof, GNAT.SHA256.Digest (Original));
      exception
         when E : Constraint_Error =>
            Rejected := Ada.Strings.Fixed.Index (Ada.Exceptions.Exception_Message (E), "B02") > 0;
      end;
      Assert (Rejected, "missing simulation distinction still refuses");
   end Check_Prose_Case;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (Caller.Create ("qualified B02 source and evidence substitution refusals", Check_Receipt'Access));
      Result.Add_Test
        (Caller.Create ("audit prose case preserves exact bindings", Check_Prose_Case'Access));
      return Result;
   end Suite;
   function Execute is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
   Filter : aliased AUnit.Test_Filters.Name_Filter;
   Options : AUnit.Options.AUnit_Options := AUnit.Options.Default_Options;
begin
   if Ada.Command_Line.Argument_Count = 1 then
      AUnit.Test_Filters.Set_Name (Filter, Ada.Command_Line.Argument (1));
      Options.Filter := Filter'Unchecked_Access;
   end if;
   if Execute (Reporter, Options) = AUnit.Failure then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Phase12_Deployment_Receipts_Tests;
