with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;
with GNAT.SHA256;
with GNAT.OS_Lib;

--  Check the frozen trial and replay independently of the model's audit.
procedure Check_Supervised is
   package IO renames Ada.Streams.Stream_IO;
   use type Ada.Directories.File_Kind;
   use type Ada.Streams.Stream_Element_Offset;
   Root : constant String := Ada.Environment_Variables.Value ("HOME")
     & "/.local/share/quality-manager/qualification/"
     & "1296b228a8d0efc5f7941cfc513c4d0211d2660e50bb10f66dcdfeb6ae5a49f8/TASK-065-4cf5250d81af/";

   function Read (Path : String) return String is
      File : IO.File_Type;
   begin
      if GNAT.OS_Lib.Is_Symbolic_Link (Path) or else Ada.Directories.Kind (Path) /= Ada.Directories.Ordinary_File then
         raise Program_Error with Path;
      end if;
      IO.Open (File, IO.In_File, Path);
      if IO.Size (File) not in 1 .. 32_768 then
         raise Program_Error with Path;
      end if;
      declare
         Data : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (IO.Size (File)));
         Last : Ada.Streams.Stream_Element_Offset;
         Result : String (1 .. Data'Length);
      begin
         IO.Read (File, Data, Last);
         if Last /= Data'Last or else not IO.End_Of_File (File) then
            raise Program_Error with Path;
         end if;
         IO.Close (File);
         for I in Data'Range loop
            Result (Integer (I)) := Character'Val (Data (I));
         end loop;
         return Result;
      end;
   end Read;

   procedure Check (Path, Expected : String) is
   begin
      if GNAT.SHA256.Digest (Read (Path)) /= Expected then
         raise Program_Error with "Evidence mismatch " & Path;
      end if;
   end Check;

   procedure Check_Audit is
      Data : constant String := Read ("docs/phase12/supervised-audit.md");
      Start : Positive := 1;
      procedure Require (Line : String) is
         Stop : constant Natural := Start + Line'Length;
      begin
         if Stop > Data'Last or else Data (Start .. Stop - 1) /= Line or else Data (Stop) /= ASCII.LF then
            raise Program_Error with "Incorrect audit field at byte" & Start'Image;
         end if;
         Start := Stop + 1;
      end Require;
   begin
      Require ("# TASK-065 supervised remediation audit");
      Require ("");
      Require ("- Plan PLAN-000001 revision 4 IMP-000001");
      Require ("- Original project PROJECT-67BB5F2C75E1EA3F");
      Require ("- Rejected INV-000001");
      Require ("- Candidate INV-000002");
      Require ("- SRC-03 4 to 3");
      Require ("- AUnit 76/76");
      Require ("- Snapshots 3/3");
      Require ("- Coverage 3379/3497 (96.62%)");
      Require ("- Original VER-000002 failed before build");
      Require ("- Replay PROJECT-4A460F18B87CAF08 VER-000001 passed confined alr build");
      Require ("- Replay SHA-256 06c46bb938a99c6a0c1372a49785da291320ccc5b1fc58e1d9a774941ce3ebd7");
      Require ("- Original workspace attested by replay false");
      Require ("- integration_authorized=false activation_authorized=false production_credit=false");
      if Start /= Data'Last + 1 then
         raise Program_Error with "Unexpected audit content";
      end if;
   end Check_Audit;
begin
   Check ("docs/phase12/supervised-proof.txt",
          "3a47507105e3014a398840999e1decedaa6e112a4c0faf8d6b5142ae828cedab");
   Check (Root & "SHA256SUMS",
          "3282a45d27099178bd6664d7a6298426c713ae8ad05a81e306df4bafa7019651");
   Check (Root & "replay-PROJECT-4A460F18B87CAF08.rec",
          "06c46bb938a99c6a0c1372a49785da291320ccc5b1fc58e1d9a774941ce3ebd7");
   Check (Root & "replay-PROJECT-4A460F18B87CAF08.rec.inputs",
          "78ef3c669551311c03f291c6a3006fb4bf6a8e69117fb283a529ec91db404bca");
   Check (Root & "INV-000001.rec",
          "2d86e3e9ac76d1ad64fc7aa347f97463d404b0401ab4e1c7997a7ca575898901");
   Check (Root & "INV-000002.rec",
          "cb1a60f7d7d1bc33f37557e643f6ef6b3f1d44afb3e721f89be7ae0b5f907ea4");
   Check (Root & "README.md",
          "272697b1251ce337ade842662e4d42cb8477cbe16d05ad5bd7428a2b79c2bf42");
   Check (Root & "RES-983B117A8CAD34E6.rec",
          "ba3345598cacbd5eba644feea0985cac0e7e6bdb49387f4795ca8e8a106782d3");
   Check (Root & "VER-000001.rec",
          "4b466b7425cb5ad16cc7bea86684a77564f9da3aec4af47952c7f4753f16b8f9");
   Check (Root & "VER-000002.rec",
          "42a057923d5ad1dfe360df22365fc9bd8b4e5ce2f4c5370b82d0ab1bba0e3abe");
   Check (Root & "candidate.patch",
          "7cfe5a205e7a966a143badaef115e81d3b0b7713bbc500fdbed5e8ad9183469d");
   Check (Root & "check_spellings.adb",
          "355540509fc69127da068e0f4c30029d4fc6432c89e20ed9b7ae3a206cc25492");
   Check (Root & "gcov-summary.txt",
          "936d715c8d2fbfcf38f55e02a63b7c5cc5d300d7724b8931e4b2150a25646007");
   Check (Root & "judge_source.adb",
          "c3b24c2a9194ad9a143283f060ce13bd47b2d5e7b6d02da9b92b75cf5cf439f1");
   if Ada.Command_Line.Argument_Count = 0 then
      Check_Audit;
   elsif Ada.Command_Line.Argument_Count /= 1 or else Ada.Command_Line.Argument (1) /= "--evidence" then
      raise Program_Error with "Unknown check";
   end if;
   Ada.Text_IO.Put_Line ("TASK-065 evidence matched. No integration or activation authority.");
end Check_Supervised;
