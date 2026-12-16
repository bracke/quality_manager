with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Improve.Storage;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Results;
with Quality_Manager.Storage;

--  Real supported Improve storage acceptance; creation belongs to this isolated test only.
procedure Deployment_Owner_Tests is
   package P renames Quality_Manager.Integrations.Processes;
   use type Jsonlib.Documents.Value_Kind;
   Root : constant String := "/tmp/qm-phase12-deployment-owner";
   Store : Improve.Storage.Store;
   Coordinator : Quality_Manager.Storage.Store;
   Status : Quality_Manager.Results.Operation_Result;
   use type Quality_Manager.Results.Result_Kind;
   Identity : Unbounded_String;
   Request : P.Request;
   Outcome : P.Execution_Result;
   Doc : Jsonlib.Documents.Document;
   Error : Jsonlib.Errors.Error_Info;

   procedure Check (Condition : Boolean; Detail : String) is
   begin
      if not Condition then raise Program_Error with Detail; end if;
   end Check;

   function Hash (Path : String) return String is
      File : Ada.Streams.Stream_IO.File_Type;
      Buffer : Ada.Streams.Stream_Element_Array (1 .. 65_536);
      Last : Ada.Streams.Stream_Element_Offset;
      Value : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
   begin
      Ada.Streams.Stream_IO.Open (File, Ada.Streams.Stream_IO.In_File, Path);
      while not Ada.Streams.Stream_IO.End_Of_File (File) loop
         Ada.Streams.Stream_IO.Read (File, Buffer, Last);
         GNAT.SHA256.Update (Value, Buffer (1 .. Last));
      end loop;
      Ada.Streams.Stream_IO.Close (File);
      return GNAT.SHA256.Digest (Value);
   end Hash;
begin
   Check (Ada.Command_Line.Argument_Count in 1 .. 2, "exact helper path required");
   if Ada.Directories.Exists (Root) then Ada.Directories.Delete_Tree (Root); end if;
   Ada.Directories.Create_Directory (Root);
   Improve.Storage.Open (Store, Root & "/improve.db", Writable => True);
   Identity := To_Unbounded_String (Improve.Storage.Identity (Store));
   Improve.Storage.Close (Store);
   Check (Length (Identity) = 36, "owner persists a real identity");
   if Ada.Command_Line.Argument_Count = 2 and then Ada.Command_Line.Argument (2) = "--prepare" then
      Quality_Manager.Storage.Open (Coordinator, Root & "/coordinator.db", True, Status);
      Check (Status.Kind = Quality_Manager.Results.Success, "isolated coordinator fixture initialization");
      Ada.Text_IO.Put_Line ("{""improve_identity"":""" & To_String (Identity)
        & """,""coordinator_identity"":""" & Quality_Manager.Storage.Identity (Coordinator) & """}");
      Quality_Manager.Storage.Close (Coordinator, Status);
      Check (Status.Kind = Quality_Manager.Results.Success, "isolated coordinator fixture close");
      return;
   end if;
   Request.Executable := To_Unbounded_String (Ada.Command_Line.Argument (1));
   Request.Arguments := [To_Unbounded_String (Root & "/improve.db")];
   Request.Working_Directory := To_Unbounded_String (Root);
   Request.Environment := [To_Unbounded_String
     ("PATH=" & Ada.Environment_Variables.Value ("PATH", "/usr/bin:/bin"))];
   Request.Timeout_Seconds := 30;
   declare
      Before : constant String := Hash (Root & "/improve.db");
   begin
      P.Execute (Request, Outcome);
      Check (Outcome.Started and then Outcome.Exit_Status = 0 and then not Outcome.Timed_Out,
             "real owner helper succeeds: " & To_String (Outcome.Error_Output));
      Jsonlib.Parsers.Parse (To_String (Outcome.Standard_Output), Doc, Error);
      Check (not Jsonlib.Errors.Failed (Error), "real helper produces JSON");
      Check (Doc.Kind (Doc.Root) = Jsonlib.Documents.Object_Value and then Doc.Length (Doc.Root) = 4,
             "closed owner contract");
      Check (Doc.As_Integer (Doc.Member (Doc.Root, "schema_version")) = 1, "owner response version");
      Check (Doc.As_Integer (Doc.Member (Doc.Root, "state_schema_version")) = 8, "owner persistence version");
      Check (Doc.As_String (Doc.Member (Doc.Root, "kind")) = "improve-state-identity", "owner discriminator");
      Check (Doc.As_String (Doc.Member (Doc.Root, "identity")) = To_String (Identity), "actual persistent UUID");
      Check (Hash (Root & "/improve.db") = Before, "read-only helper preserves every storage byte");
   end;
   Request.Arguments := [To_Unbounded_String (Root & "/missing.db")];
   P.Execute (Request, Outcome);
   Check (Outcome.Started and then Outcome.Exit_Status /= 0, "missing owner store refuses");
   Check (not Ada.Directories.Exists (Root & "/missing.db"), "owner helper never creates missing state");
   Ada.Directories.Delete_Tree (Root);
   Ada.Text_IO.Put_Line ("PASS real Improve identity, schema, read-only bytes and missing-state refusal");
end Deployment_Owner_Tests;
