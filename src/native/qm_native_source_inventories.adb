with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Model_Runner.Errors;
with Model_Runner.Framework.Candidates;
with Model_Runner.Framework.Stores;
with Model_Runner.Text;

--  Complete native source facts through the owner SDK; no transaction, model execution or integration occurs.
--  Active ownership requires the owner's ordinary exclusive open. Lock metadata may refresh; if opening recovers
--  earlier native work, this invocation refuses to produce evidence, just as the native verification helper does.
procedure QM_Native_Source_Inventories is
   package E renames Model_Runner.Errors;
   package C renames Model_Runner.Framework.Candidates;
   package S renames Model_Runner.Framework.Stores;
   Store : S.Store;
   Recovery : S.Recovery_Report;
   Status : E.Error_Info;
   Candidate, Repeated : C.Descriptor;
   Original, Proposed : C.Source_Inventory;
   Payload : Unbounded_String;
   Maximum_Output : constant := 16 * 1_024 * 1_024;

   function Recovery_Changed return Boolean is
     (Recovery.Rolled_Forward /= 0 or else Recovery.Rolled_Back /= 0 or else Recovery.Partials_Removed /= 0
      or else Recovery.Index_Rebuilt or else Length (Recovery.Index_Unread) /= 0);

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
      if Ada.Command_Line.Argument_Count /= 6 then return False; end if;
      return Ada.Command_Line.Argument (1) = "--project" and then Ada.Command_Line.Argument (2)'Length in 1 .. 4_096
        and then Ada.Command_Line.Argument (3) = "--candidate" and then Ada.Command_Line.Argument (4)'Length = 64
        and then (for all Byte of Ada.Command_Line.Argument (4) => Byte in '0' .. '9' | 'a' .. 'f')
        and then Ada.Command_Line.Argument (5) = "--format" and then Ada.Command_Line.Argument (6) = "json";
   end Arguments_Valid;

   procedure Add (Text : String) is
   begin
      if Text'Length > Maximum_Output or else Length (Payload) > Maximum_Output - Text'Length then
         raise Constraint_Error with "native source inventory output exceeds its declared bound";
      end if;
      Append (Payload, Text);
   end Add;

   function Quoted (Text : String) return String renames Model_Runner.Text.JSON_Quoted;

   function Image (Value : Natural) return String is
     (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Both));

   procedure Put (Name, Text : String) is
   begin
      Add (',' & Quoted (Name) & ':' & Quoted (Text));
   end Put;

   procedure Put_Inventory (Name : String; Value : C.Source_Inventory) is
      File_Data : C.Source_File;
   begin
      Add (',' & Quoted (Name) & ":{""digest"":" & Quoted (C.Source_Digest (Value)) & ",""files"":[");
      for Index in 1 .. C.File_Count (Value) loop
         C.File_At (Value, Index, File_Data, Status);
         if E.Is_Error (Status) then raise Constraint_Error with "native source entry is unavailable"; end if;
         if Index > 1 then Add (","); end if;
         Add ("{""path"":" & Quoted (To_String (File_Data.Path))
              & ",""sha256"":" & Quoted (To_String (File_Data.SHA256))
              & ",""bytes"":" & Image (File_Data.Bytes)
              & ",""executable_bits"":" & Image (File_Data.Executable) & '}');
      end loop;
      Add ("]}");
   end Put_Inventory;

   procedure Render is
      Execution : constant C.Execution := C.Execution_Of (Candidate);
   begin
      Add ("{""schema_version"":1,""kind"":""native-source-inventories-v1""");
      Put ("project_directory", Ada.Directories.Full_Name (Ada.Command_Line.Argument (2)));
      Put ("candidate_id", C.Identity (Candidate));
      Put ("candidate_source_root", C.Source_Root (Store, Candidate));
      Add (",""execution"":{""project_id"":" & Quoted (To_String (Execution.Project_Id)));
      Put ("task_id", To_String (Execution.Task_Id));
      Put ("generation", To_String (Execution.Generation));
      Put ("workspace_id", To_String (Execution.Workspace_Id));
      Put ("invocation_id", To_String (Execution.Invocation_Id));
      Add ("}");
      Put_Inventory ("original", Original);
      Put_Inventory ("proposed", Proposed);
      Add ("}");
   end Render;

   function Remains_Current return Boolean is
   begin
      if not C.Is_Current (Ada.Command_Line.Argument (2), Original)
        or else not C.Is_Current (C.Source_Root (Store, Candidate), Proposed)
      then return False; end if;
      C.Read (Store, Ada.Command_Line.Argument (4), Repeated, Status);
      if E.Is_Error (Status) or else C.Encoded (Repeated) /= C.Encoded (Candidate) then return False; end if;
      C.Validate_Active (Store, Repeated, Status);
      return E.Is_Ok (Status);
   end Remains_Current;
begin
   if not Arguments_Valid then
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "usage: qm_native_source_inventories --project PATH --candidate SHA256 --format json");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (2));
      return;
   end if;
   S.Open (Store, Ada.Command_Line.Argument (2), Recovery, Status);
   if E.Is_Error (Status) then Fail ("open native project through exclusive owner lifecycle"); return; end if;
   if Recovery_Changed then Fail ("native recovery changed state"); return; end if;
   C.Read (Store, Ada.Command_Line.Argument (4), Candidate, Status);
   if E.Is_Error (Status) then Fail ("read sealed native candidate"); return; end if;
   C.Validate_Active (Store, Candidate, Status);
   if E.Is_Error (Status) then Fail ("validate current native candidate ownership"); return; end if;
   C.Inspect_Source (Ada.Command_Line.Argument (2), Original, Status);
   if E.Is_Error (Status) then Fail ("capture complete original native source"); return; end if;
   Proposed := C.Inventory_Of (Candidate);
   Render;
   if not Remains_Current then Fail ("native source or execution changed during capture"); return; end if;
   S.Close (Store);
   Ada.Text_IO.Put_Line (To_String (Payload));
exception
   when Constraint_Error | Ada.Directories.Name_Error | Ada.Directories.Use_Error =>
      Fail ("native source inventory unavailable or exceeds its bound");
end QM_Native_Source_Inventories;
