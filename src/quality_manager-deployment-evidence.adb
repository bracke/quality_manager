with Ada.Environment_Variables;
with Ada.IO_Exceptions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.SHA256;
with Hostkit.FS;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Quality_Manager.Integrations.JSON_CLI;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Release_Policy;

package body Quality_Manager.Deployment.Evidence is
   package D renames Jsonlib.Documents;
   package J renames Quality_Manager.Integrations.JSON_CLI;
   package P renames Quality_Manager.Integrations.Processes;
   use Quality_Manager.Results;
   use type D.Value_Kind;
   Invalid_Evidence : exception;

   procedure Require (Condition : Boolean) is
   begin
      if not Condition then raise Invalid_Evidence; end if;
   end Require;

   function Member (Doc : D.Document; Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
      Value : D.Node;
   begin
      Require (Doc.Kind (Node) = D.Object_Value and then Doc.Has_Member (Node, Key));
      Value := Doc.Member (Node, Key);
      Require (Doc.Kind (Value) = Kind);
      return Value;
   end Member;

   function Text (Doc : D.Document; Node : D.Node; Key : String) return Unbounded_String is
      Value : constant String := Doc.As_String (Member (Doc, Node, Key, D.String_Value));
   begin
      Require (Value'Length in 1 .. 4_096
               and then (for all C of Value => C >= ' ' and then C /= ASCII.DEL));
      return To_Unbounded_String (Value);
   end Text;

   function Valid_UUID (Value : String) return Boolean is
   begin
      if Value'Length /= 36 or else Value = "00000000-0000-0000-0000-000000000000" then return False; end if;
      for I in Value'Range loop
         if I - Value'First in 8 | 13 | 18 | 23 then
            if Value (I) /= '-' then return False; end if;
         elsif Value (I) not in '0' .. '9' | 'a' .. 'f' then return False;
         end if;
      end loop;
      return True;
   end Valid_UUID;

   function Hash (Doc : D.Document; Node : D.Node; Key : String) return Unbounded_String is
      Value : constant Unbounded_String := Text (Doc, Node, Key);
   begin
      Require (Length (Value) = 64
               and then (for all C of To_String (Value) => C in '0' .. '9' | 'a' .. 'f'));
      return Value;
   end Hash;

   procedure Parse (Source : String; Doc : in out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Source, Doc, Error, (Max_Depth => 8, Max_Length => 65_536,
                             Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error) and then Doc.Kind (Doc.Root) = D.Object_Value);
   end Parse;

   procedure Inspect
     (Settings : Quality_Manager.Config.Settings; Path : String;
      Value : out Observation; Result : out Operation_Result;
      Wait_For_Quality : Boolean := True; Status_Project : Natural := 0) is
      Doc : D.Document;
      Expected : Expectations;
      Helper, Helper_Hash : Unbounded_String;
      Input_Hash : Unbounded_String;
      Digests : D.Node;
      Names : constant array (Tool_Role) of Unbounded_String :=
        [To_Unbounded_String ("ada_quality"), To_Unbounded_String ("ada_quality_summary"),
         To_Unbounded_String ("improve"), To_Unbounded_String ("model_runner"),
         To_Unbounded_String ("model_runner_evidence")];

      procedure Probe
        (State : String; Identity : out Unbounded_String; Result : out Operation_Result) is
         Args, Environment : P.String_Vectors.Vector;
         Response : J.Response;
         Reply : D.Document;
      begin
         Identity := Null_Unbounded_String;
         Require (Hostkit.FS.Is_Executable (To_String (Helper))
                  and then Digest (To_String (Helper)) = To_String (Helper_Hash));
         Args.Append (To_Unbounded_String (State));
         Environment.Append (To_Unbounded_String
           ("PATH=" & Ada.Environment_Variables.Value ("PATH", "/usr/bin:/bin")));
         J.Execute (To_String (Helper), Args, "", Environment, J.Improve_Contract, 1, 30, 65_536,
                    Response, "kind", "improve-state-identity");
         Result := Response.Status;
         if Result.Kind /= Success then return; end if;
         Parse (To_String (Response.Document), Reply);
         Require (Reply.Length (Reply.Root) = 4);
         Require (Reply.As_Integer (Member (Reply, Reply.Root, "state_schema_version", D.Integer_Value)) = 8);
         Identity := Text (Reply, Reply.Root, "identity");
         Require (Valid_UUID (To_String (Identity)));
         Require (Digest (To_String (Helper)) = To_String (Helper_Hash));
      end Probe;
   begin
      Value := (Valid => False, Input_SHA256 => Null_Unbounded_String);
      Result := Make_Result (Invalid_Request, "explicit deployment evidence required", "qm.deployment.evidence");
      Require (Path'Length in 1 .. 4_096 and then Path (Path'First) = '/');
      declare
         Source : constant String := Quality_Manager.Release_Policy.Read_Regular_File (Path);
      begin
         Require (Source'Length <= 65_536);
         Input_Hash := To_Unbounded_String (GNAT.SHA256.Digest (Source));
         Parse (Source, Doc);
      end;
      Require (Doc.Length (Doc.Root) = 8);
      Require (Doc.As_Integer (Member (Doc, Doc.Root, "schema_version", D.Integer_Value)) = 1);
      Expected.Deployment_Identity := Text (Doc, Doc.Root, "deployment_identity");
      Expected.Coordinator_Identity := Text (Doc, Doc.Root, "coordinator_identity");
      Expected.Quality_Identity := Text (Doc, Doc.Root, "quality_identity");
      Expected.Improve_Identity := Text (Doc, Doc.Root, "improve_identity");
      Require (Valid_UUID (To_String (Expected.Coordinator_Identity))
               and then Valid_UUID (To_String (Expected.Quality_Identity))
               and then Valid_UUID (To_String (Expected.Improve_Identity)));
      Helper := Text (Doc, Doc.Root, "improve_identity_helper");
      Require (Element (Helper, 1) = '/');
      Helper_Hash := Hash (Doc, Doc.Root, "improve_identity_helper_sha256");
      Digests := Member (Doc, Doc.Root, "executables", D.Object_Value);
      Require (Doc.Length (Digests) = 5);
      for Role in Tool_Role loop
         Expected.Executable_SHA256 (Role) := Hash (Doc, Digests, To_String (Names (Role)));
      end loop;
      Quality_Manager.Deployment.Inspect
        (Settings, Expected, Value, Result, Probe'Unrestricted_Access, Wait_For_Quality, Status_Project);
      if Result.Kind = Success then
         Require (Digest (Path) = To_String (Input_Hash)
                  and then Digest (To_String (Helper)) = To_String (Helper_Hash));
         Value.Input_SHA256 := To_Unbounded_String (GNAT.SHA256.Digest
           (To_String (Value.Input_SHA256) & To_String (Input_Hash) & To_String (Helper_Hash)));
      end if;
   exception
      when Invalid_Evidence | Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error
         | Ada.IO_Exceptions.Data_Error =>
         Value := (Valid => False, Input_SHA256 => Null_Unbounded_String);
         Result := Make_Result (Incompatible_Contract, "missing, changed or invalid deployment evidence",
                                "qm.deployment.evidence");
   end Inspect;
end Quality_Manager.Deployment.Evidence;
