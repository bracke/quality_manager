with Ada.Directories;
with Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with Hostkit.Durability;
with Hostkit.FS;
with Hostkit.Host;
with Quality_Manager.Production;
with Quality_Manager.Release_Policy;

package body Quality_Manager.Incidents.Journal is
   use Ada.Strings.Unbounded;
   package OS renames GNAT.OS_Lib;
   package Dur renames Hostkit.Durability;
   use type OS.File_Descriptor, Dur.Outcome;
   function Read (Path : String) return String renames Release_Policy.Read_Regular_File;

   function Path (Directory, Name, Key : String) return String is
   begin
      if not Production.Hex (Key) or else Directory'Length < 2 or else Directory (Directory'First) /= '/'
        or else Hostkit.FS.Canonical_Path (Directory) /= Directory
      then raise Invalid; end if;
      return Directory & "/incident-" & Name & "-" & Key;
   end Path;

   procedure Publish (Directory, Target, Bytes : String; Immutable : Boolean) is
      Temp : constant String := Target & ".tmp" & Hostkit.Host.Own_Process_Id'Image;
      FD : OS.File_Descriptor;
      Closed, Done : Boolean;
      procedure Remove is
      begin
         OS.Delete_File (Temp, Done);
      end Remove;
   begin
      if Hostkit.FS.Is_Link (Target) or else Hostkit.FS.Is_Link (Temp) then raise Invalid; end if;
      if Immutable and then Ada.Directories.Exists (Target) then
         if Read (Target) /= Bytes then raise Invalid; end if;
         return;
      end if;
      FD := OS.Create_New_File (Temp, OS.Binary);
      if FD = OS.Invalid_FD then raise Invalid; end if;
      Done := OS.Write (FD, Bytes'Address, Bytes'Length) = Bytes'Length
        and then Dur.Sync_Descriptor (Integer (FD)) = Dur.Synced;
      OS.Close (FD, Closed);
      if not Done or else not Closed or else
        not (if Immutable then Hostkit.FS.Move_No_Replace (Temp, Target)
             else Hostkit.FS.Replace_File (Temp, Target))
      then
         Remove;
         raise Invalid;
      end if;
      if Dur.Sync_Directory (Directory) /= Dur.Synced then raise Invalid; end if;
   end Publish;

   function Load (Directory, Parent : String) return Incident is
      Head : constant String := Path (Directory, "head", Parent);
   begin
      if Hostkit.FS.Is_Link (Head) then raise Invalid; end if;
      if not Ada.Directories.Exists (Head) then return (others => <>); end if;
      declare
         Key : constant String := Read (Head);
         Bytes : constant String := Read (Path (Directory, "event", Key));
         Item : constant Incident := Decode (Bytes);
      begin
         if Identity (Bytes) /= Key or else Item.Parent /= Parent then raise Invalid; end if;
         return Item;
      end;
   end Load;

   procedure Append (Directory : String; Event : Incident) is
      Parent : constant String := To_String (Event.Parent);
      Prior : constant Incident := Load (Directory, Parent);
      Bytes : constant String := Encode (Event);
      Key : constant String := Identity (Bytes);
   begin
      if Prior = Event then return; end if;
      if (if Prior.Occurrences = 0 then Event.Previous /= ""
          else Event.Previous /= Identity (Encode (Prior)))
      then raise Invalid; end if;
      Publish (Directory, Path (Directory, "event", Key), Bytes, True);
      Publish (Directory, Path (Directory, "head", Parent), Key, False);
   end Append;

   procedure Checkpoint (Directory, Cursor : String) is
   begin
      if Directory'Length < 2 or else Directory (Directory'First) /= '/'
        or else Hostkit.FS.Canonical_Path (Directory) /= Directory
        or else Cursor'Length not in 1 .. 1_024
        or else (for some C of Cursor => C not in '!' .. '~')
      then raise Invalid; end if;
      Publish (Directory, Directory & "/observer.cursor", Cursor, False);
   end Checkpoint;

   procedure Propose (Directory : String; Event : Incident; Data : String) is
   begin
      if Data'Length not in 1 .. 4_096 or else Next_Action (Event) /= Investigate
        or else Load (Directory, To_String (Event.Parent)) /= Event
      then raise Invalid; end if;
      Publish (Directory, Path (Directory, "plan", Identity (Encode (Event))), Data, True);
   end Propose;

   procedure Record_Report (Directory, Parent, Inputs, Report : String) is
      Item : constant Incident := Load (Directory, Parent);
   begin
      if Item.Occurrences = 0 then return; end if;
      if not Production.Hex (Inputs) or else not Production.Hex (Report) then raise Invalid; end if;
      Publish (Directory, Path (Directory, "report", Identity (Encode (Item) & Inputs & Report)),
               Inputs & Report, True);
   end Record_Report;

   function Reported (Directory : String; Event : Incident; Inputs, Report : String) return Boolean is
   begin
      if Event.Occurrences = 0 or else not Production.Hex (Inputs) or else not Production.Hex (Report)
      then return False; end if;
      declare
         Receipt : constant String :=
           Path (Directory, "report", Identity (Encode (Event) & Inputs & Report));
      begin
         return Ada.Directories.Exists (Receipt) and then Read (Receipt) = Inputs & Report;
      end;
   end Reported;
end Quality_Manager.Incidents.Journal;
