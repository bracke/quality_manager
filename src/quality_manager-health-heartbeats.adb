with Ada.Calendar.Conversions;
with Ada.IO_Exceptions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with GNAT.SHA256;
with Hostkit.FS;
with Hostkit.Host;
with Hostkit.Process;
with Quality_Manager.Frames;
with Quality_Manager.Production;
with Quality_Manager.Release_Policy;

package body Quality_Manager.Health.Heartbeats is
   use Results;
   package OS renames GNAT.OS_Lib;
   use type OS.File_Descriptor;
   Name : constant String := "/coordinator.pulse";

   function Valid (Directory, Invocation, Pin : String) return Boolean is
     (Directory'Length > 1 and then Directory (Directory'First) = '/'
      and then Invocation'Length = 32
      and then (for all C of Invocation => C in 'a' .. 'f' | '0' .. '9')
      and then Production.Hex (Pin) and then Hostkit.FS.Canonical_Path (Directory) = Directory);

   function Encode (Invocation, Pin : String; Beat : Supervisor.Pulse) return String is
      Data : Text;
   begin
      Frames.Put (Data, Beat.At_Time'Image);
      Frames.Put (Data, "coordinator-pulse-v1");
      Frames.Put (Data, Invocation);
      Frames.Put (Data, Pin);
      Frames.Put (Data, Beat.Source.Version'Image);
      Frames.Put (Data, To_String (Beat.Source.Deployment));
      Frames.Put (Data, To_String (Beat.Source.Store_Id));
      Frames.Put (Data, Beat.Source.PID'Image);
      Frames.Put (Data, To_String (Beat.Source.Instance));
      return To_String (Data);
   end Encode;

   procedure Publish
     (Directory, Invocation, Deployment, Store, Pin : String; Result : out Operation_Result)
   is
      PID : constant Natural := Hostkit.Host.Own_Process_Id;
      Instance : constant String := Hostkit.Process.Identity_Of (PID);
      Source : constant Supervisor.Registration :=
        (1, To_Unbounded_String (Deployment), To_Unbounded_String (Store), To_Unbounded_String (Instance), PID);
      Now : constant Seconds := Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
      Data : constant String := Encode (Invocation, Pin, (Source, Now));
      Target : constant String := Directory & Name;
      Temp : constant String := Target & "." & GNAT.SHA256.Digest (Data);
      File : OS.File_Descriptor;
      Written : Integer;
      Closed : Boolean;
   begin
      Result := Make_Result (Invalid_Request, "invalid coordinator heartbeat");
      if not Valid (Directory, Invocation, Pin) or else Deployment = "" or else Store = ""
        or else Instance'Length not in 1 .. 256 or else Data'Length > 2_048
      then
         return;
      end if;
      Result := Make_Result (Temporarily_Unavailable, "cannot publish coordinator heartbeat");
      File := OS.Create_New_File (Temp, OS.Binary);
      if File = OS.Invalid_FD then return; end if;
      Written := OS.Write (File, Data'Address, Data'Length);
      OS.Close (File, Closed);
      if Written /= Data'Length or else not Closed or else not Hostkit.FS.Replace_File (Temp, Target) then
         OS.Delete_File (Temp, Closed);
         return;
      end if;
      Result := Make_Result (Success);
   end Publish;

   function Observe
     (Directory, Invocation, Pin, Store : String; Policy : Config.Production_Options;
      Expected : Supervisor.Registration) return Supervisor.Observation
   is
      Beat : Supervisor.Pulse := (Expected, 0);
      Invalid : constant Supervisor.Observation :=
        (Result => Make_Result (Integrity_Error, "unverified coordinator heartbeat"), others => <>);
   begin
      if not Valid (Directory, Invocation, Pin) then return Invalid; end if;
      declare
         Data : constant String := Release_Policy.Read_Regular_File (Directory & Name);
         Cursor : Positive := 1;
      begin
         if Data'Length > 2_048 then return Invalid; end if;
         Beat.At_Time := Seconds'Value (Frames.Take (Data, Cursor));
         if Encode (Invocation, Pin, Beat) /= Data then return Invalid; end if;
      end;
      return Supervisor.Inspect (Policy, Store, Expected, Beat);
   exception
      when Frames.Invalid | Constraint_Error | Ada.IO_Exceptions.Data_Error
        | Ada.IO_Exceptions.Use_Error | Ada.IO_Exceptions.Name_Error =>
         return Invalid;
   end Observe;
end Quality_Manager.Health.Heartbeats;
