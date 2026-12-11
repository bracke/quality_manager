with Ada.Directories;
with Ada.IO_Exceptions;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with CryptoLib.Hashes;
with Hostkit.Fs;
with Jsonlib.Documents; use Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Quality_Manager.Config;

package body Quality_Manager.Integrations.Quality.Operations is
   use type Interfaces.Unsigned_64;
   use type Results.Result_Kind;
   use Results;
   Contract : constant String := "assessment-operation-v1";
   Invalid_Contract : exception;
   Sorted : constant Jsonlib.Serializers.Options :=
     (Sort_Members => True, others => <>);

   procedure Require (Condition : Boolean) is
   begin
      if not Condition then raise Invalid_Contract; end if;
   end Require;

   function Field (Doc : Document; Parent : Node; Name : String; Kind : Value_Kind) return Node is
      Value : constant Node := Doc.Member (Parent, Name);
   begin
      Require (Is_Present (Value));
      Require (Doc.Kind (Value) = Kind);
      return Value;
   end Field;

   function Text (Doc : Document; Parent : Node; Name : String) return String is
     (Doc.As_String (Field (Doc, Parent, Name, String_Value)));

   function Number (Value : Natural) return String is
     (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Both));

   Field_Names : constant Field_Values :=
     [To_Unbounded_String ("version"), To_Unbounded_String ("operation"),
      To_Unbounded_String ("database_identity"), To_Unbounded_String ("project_id"),
      To_Unbounded_String ("project_path"), To_Unbounded_String ("scope"),
      To_Unbounded_String ("scope_identity"), To_Unbounded_String ("candidate_manifest_sha256"),
      To_Unbounded_String ("source_fingerprint"), To_Unbounded_String ("policy_fingerprint"),
      To_Unbounded_String ("toolchain_fingerprint"), To_Unbounded_String ("dependency_fingerprint"),
      To_Unbounded_String ("profile_fingerprint"), To_Unbounded_String ("attempt_identity")];

   function Name (Value : Binding_Field) return String is (To_String (Field_Names (Value)));

   procedure Parse (Value : String; Doc : in out Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Require (Value'Length in 1 .. 32_768 and then Config.Is_Valid_UTF_8 (Value));
      Jsonlib.Parsers.Parse
        (Value, Doc, Error, (Max_Depth => 4, Max_Length => 32_768,
                            Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error));
      Require (Doc.Kind (Doc.Root) = Object_Value);
      Require (Doc.As_Integer (Field (Doc, Doc.Root, "schema_version", Integer_Value)) = 1);
      Require (Text (Doc, Doc.Root, "contract") = Contract);
   end Parse;

   function Token (Value : String) return Boolean is
     (Value'Length in 1 .. 128 and then
        (for all Byte of Value => Byte in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '.' | ':' | '-' | '_'));

   function Opaque (Value : String) return Boolean is
     (Value'Length in 1 .. 512 and then (for all Byte of Value => Byte in '!' .. '~'));

   function Policy_Image (Value : String) return Boolean is
   begin
      return Value'Length in 2 .. 21 and then Value (Value'First) = ' '
        and then Interfaces.Unsigned_64'Image (Interfaces.Unsigned_64'Value (Value)) = Value;
   exception
      when Constraint_Error => return False;
   end Policy_Image;

   function Canonical_Path (Value : String) return Boolean is
      First : Positive := Value'First + 1;
   begin
      if Value'Length not in 1 .. 4_096 or else Value (Value'First) /= '/'
        or else (for some Byte of Value => Character'Pos (Byte) < 32 or else Byte = ASCII.DEL)
      then return False; end if;
      if Value'Length = 1 then return True; end if;
      if Value (Value'Last) = '/' then return False; end if;
      while First <= Value'Last loop
         declare
            Last : Natural := Ada.Strings.Fixed.Index (Value, "/", From => First);
         begin
            if Last = 0 then Last := Value'Last + 1; end if;
            if Value (First .. Last - 1) in "" | "." | ".." then return False; end if;
            First := Last + 1;
         end;
      end loop;
      return True;
   end Canonical_Path;

   function Request_Digest (Values : Field_Values) return String is
      use Ada.Streams;
      Context : CryptoLib.Hashes.SHA256_Context;
      Hex : constant String := "0123456789abcdef";
      Output : String (1 .. 64);
      Cursor : Positive := 1;

      procedure Append (Value : String) is
         Header : Stream_Element_Array (1 .. 8);
         Bytes : Stream_Element_Array (1 .. Stream_Element_Offset (Value'Length));
         Count : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64 (Value'Length);
      begin
         for Index in Header'Range loop
            Header (Index) := Stream_Element
              (Interfaces.Shift_Right (Count, Natural (8 - Index) * 8) and 255);
         end loop;
         for Index in Value'Range loop
            Bytes (Stream_Element_Offset (Index - Value'First + 1)) := Stream_Element (Character'Pos (Value (Index)));
         end loop;
         CryptoLib.Hashes.Update (Context, Header);
         CryptoLib.Hashes.Update (Context, Bytes);
      end Append;
   begin
      CryptoLib.Hashes.Initialize_SHA256 (Context);
      Append ("ada-quality-assessment-operation-v1");
      for Item in Binding_Field loop
         Append (case Item is when Database_Field => "database", when Project_Field => "project",
                 when others => Name (Item));
         Append (To_String (Values (Item)));
      end loop;
      for Byte of CryptoLib.Hashes.Finalize (Context) loop
         Output (Cursor) := Hex (Natural (Byte) / 16 + 1);
         Output (Cursor + 1) := Hex (Natural (Byte) mod 16 + 1);
         Cursor := Cursor + 2;
      end loop;
      return Output;
   end Request_Digest;

   procedure Read_Body (Doc : Document; Body_Node : Node; Value : out Binding) is
   begin
      Require (Doc.Length (Body_Node) = 14);
      for Item in Binding_Field loop
         if Item in Version_Field | Project_Field then
            declare
               Integer_Value : constant Long_Long_Integer :=
                 Doc.As_Integer (Field (Doc, Body_Node, Name (Item), Jsonlib.Documents.Integer_Value));
            begin
               Require (Integer_Value in 1 .. Long_Long_Integer (Natural'Last));
               Value.Fields (Item) := To_Unbounded_String (Number (Natural (Integer_Value)));
            end;
         else
            Value.Fields (Item) := To_Unbounded_String (Text (Doc, Body_Node, Name (Item)));
         end if;
      end loop;
      Require (To_String (Value.Fields (Version_Field)) = "1");
      Require (Token (To_String (Value.Fields (Operation_Field))));
      Require (To_String (Value.Fields (Scope_Field)) = "registered");
      Require (Length (Value.Fields (Scope_Identity_Field)) = 0 and then Length (Value.Fields (Manifest_Field)) = 0);
      Require (Canonical_Path (To_String (Value.Fields (Path_Field))));
      Require (Opaque (To_String (Value.Fields (Database_Field))));
      for Item in Source_Field .. Attempt_Field loop
         Require (Opaque (To_String (Value.Fields (Item))) or else
                    (Item = Policy_Field and then Policy_Image (To_String (Value.Fields (Item)))));
      end loop;
      Require (To_String (Value.Fields (Toolchain_Field)) /= "toolchain-unavailable");
      Value.SHA256 := To_Unbounded_String (Request_Digest (Value.Fields));
   end Read_Body;

   procedure Decode_Request (Text : String; Value : out Binding; Result : out Operation_Result) is
      Doc : Document;
   begin
      Value := (others => <>);
      Require (Text'Length <= 16_384);
      Parse (Text, Doc);
      Require (Doc.Length (Doc.Root) = 4);
      Require (Operations.Text (Doc, Doc.Root, "kind") = "assessment-operation-request");
      Read_Body (Doc, Field (Doc, Doc.Root, "request", Object_Value), Value);
      Value.Document := To_Unbounded_String (Jsonlib.Serializers.To_String (Doc, Sorted));
      Require (Length (Value.Document) <= 16_384);
      Result := Make_Result (Success);
   exception
      when Invalid_Contract | Constraint_Error =>
         Value := (others => <>);
         Result := Make_Result (Incompatible_Contract, "invalid assessment request contract", "qm.quality.request");
   end Decode_Request;

   function Encoded (Value : Binding) return String is (To_String (Value.Document));
   function Digest (Value : Binding) return String is (To_String (Value.SHA256));
   function Source_Fingerprint (Value : Binding) return String is (To_String (Value.Fields (Source_Field)));

   function Matches
     (Value : Binding; Project : Identities.Project_Key;
      Operation, Attempt, Source, Policy, Toolchain : String) return Boolean is
     (Length (Value.Document) > 0
      and then To_String (Value.Fields (Operation_Field)) = Operation
      and then Value.Fields (Database_Field) = Project.Quality_Database_Id
      and then To_String (Value.Fields (Project_Field)) = Number (Project.Quality_Project_Id)
      and then Value.Fields (Path_Field) = Project.Canonical_Path
      and then To_String (Value.Fields (Attempt_Field)) = Attempt
      and then To_String (Value.Fields (Source_Field)) = Source
      and then To_String (Value.Fields (Policy_Field)) = Policy
      and then To_String (Value.Fields (Toolchain_Field)) = Toolchain);

   procedure Decode_Receipt
     (Text, Command : String; Expected : Binding; Value : out Snapshot;
      Result : out Operation_Result) is separate;

   procedure Invoke
     (Item : Adapter; Command : String; Arguments : Processes.String_Vectors.Vector;
      Profile : String; Response : out JSON_CLI.Response) is separate;

   procedure Capabilities (Item : Adapter; Result : out Operation_Result) is separate;

   procedure Bind_Request
     (Item : Adapter; Project : Positive; Operation, Attempt, Profile : String;
      Value : out Binding; Result : out Operation_Result) is separate;

   procedure Lookup
     (Item : Adapter; Expected : Binding; Value : out Snapshot; Result : out Operation_Result) is separate;

   procedure Execute
     (Item : Adapter; Expected : Binding; Worker, Profile : String; Recover : Boolean;
      Value : out Snapshot; Result : out Operation_Result) is separate;
end Quality_Manager.Integrations.Quality.Operations;
