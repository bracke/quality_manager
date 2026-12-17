with Hostkit.Lease_Files;
with Ada.Finalization;

separate (QM_Backup_Inventory.Publication)
package body Schedule is
   package Locks renames Hostkit.Lease_Files;
   use type Locks.Open_Outcome;
   type Holder is new Ada.Finalization.Limited_Controlled with record
      File : Locks.Lease;
   end record;
   overriding procedure Finalize (Item : in out Holder) is
   begin
      if Locks.Is_Held (Item.File) then Locks.Release (Item.File); end if;
   end Finalize;

   type Point is record
      Stamp : Timestamp;
      Hash : Text;
   end record;
   package History is new Ada.Containers.Vectors (Positive, Point);
   type Event is (Started, Sealed, Committed, Cancelled, Removing, Removed, Restored);
   Max_Log : constant := 32 * 1_024 ** 2;
   function Leaf (Stamp : Timestamp) return String is
     ("scheduled-" & Ada.Strings.Fixed.Trim (Stamp'Image, Ada.Strings.Both));

   function Run_Once
     (Sources : Bindings; Parent, State, Deployment : String; Now : Timestamp; Interval, Keep : Positive;
      Mode : Action; Approval, Protected_SHA256 : String;
      Stage : not null access function (Pending : String) return Inventory;
      Validate : not null access procedure) return Report is
      Path : constant String := State & "/backup-schedule.v1";
      Base : constant M.Entry_Identity := M.Entry_Identity_Of (Parent);
      Guard : Holder;
      Points : History.Vector;
      Chain : Text;
      Offset : Long_Long_Integer := 0;
      Last : Event := Cancelled;
      Pending : Point := (1, Null_Unbounded_String);
      Result : Report;
      function Id (Value : Point) return String is (Parent & "/" & Leaf (Value.Stamp));
      function Binding_Key return String is
         Data : Text;
      begin
         Frames.Put (Data, "backup-schedule-v1");
         Frames.Put (Data, Deployment);
         Frames.Put (Data, Parent);
         Frames.Put (Data, State);
         for Source of Sources loop
            Require (Length (Source.Identity) > 0 and then Length (Source.Path) > 0, "missing owner binding");
            Frames.Put (Data, To_String (Source.Identity));
            Frames.Put (Data, To_String (Source.Path));
         end loop;
         return GNAT.SHA256.Digest (To_String (Data));
      end Binding_Key;
      procedure Fence is
      begin
         Validate.all;
         Require (Locks.Path_Matches (Guard.File, Path) and then Locks.Size (Guard.File) = Offset
                  and then M.Entry_Identity_Of (Parent) = Base and then M.Private_To_Current_User (Parent),
                  "scheduler lease or destination changed");
      end Fence;

      function Payload (Kind : Event; Value : Point) return String is
         Data : Text;
      begin
         Frames.Put (Data, Kind'Image);
         Frames.Put (Data, Value.Stamp'Image);
         Frames.Put (Data, To_String (Value.Hash));
         return To_String (Data);
      end Payload;

      procedure Record_Event (Kind : Event; Value : Point; Save : Boolean; Expected : String := "") is
         Raw : constant String := Payload (Kind, Value);
         Digest : constant String := GNAT.SHA256.Digest (To_String (Chain) & Raw);
         Valid : Boolean := False;
      begin
         Require (Save or else Digest = Expected, "journal checksum mismatch");
         case Kind is
            when Started =>
               Valid := Last in Cancelled | Committed | Removed | Restored and then Length (Value.Hash) = 0
                 and then (Points.Is_Empty or else Value.Stamp > Points.Last_Element.Stamp);
            when Sealed =>
               Valid := Last = Started and then Pending.Stamp = Value.Stamp and then Length (Value.Hash) = 64;
            when Committed =>
               Valid := Last = Sealed and then Pending = Value;
               if Valid then Points.Append (Value); end if;
            when Cancelled =>
               Valid := Last = Started and then Pending = Value;
            when Removing =>
               Valid := Last in Cancelled | Committed | Removed | Restored and then Points.Last_Index > 1
                 and then Points.Contains (Value) and then Points.Last_Element /= Value;
            when Restored =>
               Valid := Last = Removing and then Pending = Value;
            when Removed =>
               Valid := Last = Removing and then Pending = Value;
               if Valid then Points.Delete (Points.Find_Index (Value)); end if;
         end case;
         Require (Valid, "invalid schedule journal transition");
         if Save then
            declare
               Bytes : constant String := Raw & Digest;
               Data : Ada.Streams.Stream_Element_Array (1 .. Bytes'Length);
            begin
               for J in Data'Range loop Data (J) := Character'Pos (Bytes (Positive (J))); end loop;
               Fence;
               Require (Offset + Bytes'Length <= Max_Log and then
                        Locks.Write_At (Guard.File, Data, Ada.Streams.Stream_Element_Offset (Offset)),
                        "cannot persist schedule transition");
               Offset := Offset + Bytes'Length;
            end;
         end if;
         Last := Kind;
         Pending := Value;
         Chain := U (Digest);
      end Record_Event;

      procedure Replay is
         Block : Ada.Streams.Stream_Element_Array (1 .. 8192);
         Data : Text;
         procedure Parse (Raw : String) is
            Cursor : Positive := 1;
            function Take return String is (Frames.Take (Raw, Cursor));
         begin
            while Cursor <= Raw'Last loop
               declare
                  Start : constant Positive := Cursor;
                  Kind : constant Event := Event'Value (Take);
                  Stamp : constant Timestamp := Timestamp'Value (Take);
                  Value : constant Point := (Stamp, U (Take));
               begin
                  Require (Raw (Start .. Cursor - 1) = Payload (Kind, Value), "noncanonical backup history");
                  Record_Event (Kind, Value, False, Raw (Cursor .. Cursor + 63));
                  Cursor := Cursor + 64;
               end;
            end loop;
         end Parse;
      begin
         Offset := Locks.Size (Guard.File);
         Require (Offset in 0 .. Max_Log, "invalid schedule size");
         while Long_Long_Integer (Length (Data)) < Offset loop
            declare
               Count : constant Positive := Positive'Min (8192, Positive (Offset) - Length (Data));
               Chunk : String (1 .. Count);
            begin
               Require (Locks.Read_At (Guard.File, Block (1 .. Ada.Streams.Stream_Element_Offset (Count)),
                                      Ada.Streams.Stream_Element_Offset (Length (Data))), "unreadable schedule");
               for J in Chunk'Range loop
                  Chunk (J) := Character'Val (Block (Ada.Streams.Stream_Element_Offset (J)));
               end loop;
               Append (Data, Chunk);
            end;
         end loop;
         Parse (To_String (Data));
      exception
         when Frames.Invalid | Constraint_Error => raise Refused with "damaged backup history";
      end Replay;

      procedure Check_Point (Value : Point; Directory : String) is
         Data : constant Inventory := Load (Directory, Leaf (Value.Stamp), To_String (Value.Hash), False);
      begin
         for Who in Owner loop
            Require (Data.Sources (Who).Identity = Sources (Who).Identity, "backup owner changed");
         end loop;
      end Check_Point;

      procedure Seal (Digest : String) is
      begin
         Record_Event (Sealed, (Now, U (Digest)), True);
      end Seal;

      procedure Recover is
         Final : constant String := Id (Pending);
         Temp : constant String := Parent & "/pending-" & Leaf (Pending.Stamp);
      begin
         Require (Mode = Tick, "incomplete schedule requires reconciliation");
         Fence;
         if Last = Removing then
            declare
               Retiring : constant String := Parent & "/pending-retire-" & Leaf (Pending.Stamp);
            begin
               Require (not Hostkit.Fs.Is_Link (Final) and then not Hostkit.Fs.Is_Link (Retiring)
                        and then not (D.Exists (Final) and D.Exists (Retiring)), "ambiguous retirement");
               Check_Point (Points.Last_Element, Id (Points.Last_Element));
               if D.Exists (Retiring) then
                  Check_Point (Pending, Retiring);
                  Fence;
                  Move (Retiring, Final);
               end if;
               if D.Exists (Final) then Check_Point (Pending, Final); end if;
               Require (H.Sync_Directory (Parent) = H.Synced, "unconfirmed retirement");
               Record_Event ((if D.Exists (Final) then Restored else Removed), Pending, True);
               Result := (Reconciled, U (Leaf (Pending.Stamp)), Pending.Hash, Null_Unbounded_String, Points.Last_Index);
               return;
            end;
         end if;
         Require (not Hostkit.Fs.Is_Link (Temp) and then not Hostkit.Fs.Is_Link (Final), "unsafe recovery path");
         if Last = Started then
            Require (not D.Exists (Final) and then not D.Exists (Temp), "unsealed backup needs investigation");
            Record_Event (Cancelled, Pending, True);
         else
            Require (D.Exists (Final) xor D.Exists (Temp), "ambiguous publication");
            if D.Exists (Temp) then
               Check_Point (Pending, Temp);
               Fence;
               Move (Temp, Final);
            end if;
            Check_Point (Pending, Final);
            Require (H.Sync_Directory (Parent) = H.Synced, "unconfirmed publication");
            Record_Event (Committed, Pending, True);
         end if;
         Result := (Reconciled, U (Leaf (Pending.Stamp)), Pending.Hash, Null_Unbounded_String, Points.Last_Index);
      end Recover;

      procedure Retire (Value : Point) is
         Final : constant String := Id (Value);
         Temp : constant String := Parent & "/pending-retire-" & Leaf (Value.Stamp);
         Original : constant M.Entry_Identity := M.Entry_Identity_Of (Final);
         Token : constant String := GNAT.SHA256.Digest
           (To_String (Chain) & Interval'Image & Keep'Image & Protected_SHA256 & Payload (Removing, Value));
      begin
         Result := (Proposed, U (Leaf (Value.Stamp)), Value.Hash, U (Token), Points.Last_Index);
         if Mode /= Prune then return; end if;
         Require (Approval = Token and then Original.Available and then not D.Exists (Temp)
                  and then not Hostkit.Fs.Is_Link (Temp), "stale or absent prune approval");
         Check_Point (Points.Last_Element, Id (Points.Last_Element));
         Check_Point (Value, Final);
         Record_Event (Removing, Value, True);
         Fence;
         Require (Original = M.Entry_Identity_Of (Final), "retirement source changed");
         Move (Final, Temp);
         Check_Point (Value, Temp);
         Fence;
         Require (Original = M.Entry_Identity_Of (Temp) and then H.Sync_Directory (Parent) = H.Synced,
                  "retirement needs reconciliation");
         D.Delete_Tree (Temp);
         Require (H.Sync_Directory (Parent) = H.Synced, "retirement durability unknown");
         Record_Event (Removed, Value, True);
         Result.State := Pruned;
         Result.Retained := Points.Last_Index;
      end Retire;
   begin
      Require (Interval <= 604_800 and then Keep <= 10_000 and then Deployment /= "", "invalid schedule");
      Check_Path (Parent);
      Check_Path (State);
      Validate.all;
      Require (Base.Available and then M.Private_To_Current_User (Parent) and then M.Private_To_Current_User (State)
               and then D.Kind (Parent) = D.Directory and then D.Kind (State) = D.Directory
               and then Ada.Strings.Fixed.Index (State & "/", Parent & "/") /= 1
               and then Ada.Strings.Fixed.Index (Parent & "/", State & "/") /= 1, "unsafe schedule directories");
      Chain := U (Binding_Key);
      if not D.Exists (Path) then
         Require (not Hostkit.Fs.Is_Link (Path) and then Protected_SHA256 = "" and then Mode /= Prune,
                  "missing schedule evidence");
         if Mode = Preview then return (State => Due, others => <>); end if;
         Require (Locks.Create (Path, Guard.File) = Locks.Opened, "cannot initialize backup schedule");
         Locks.Release (Guard.File);
         Require (H.Sync_Directory (State) = H.Synced, "schedule initialization not durable");
      end if;
      Require (Locks.Open (Path, Locks.Exclusive, Mode /= Preview, Guard.File) = Locks.Opened,
               "backup schedule busy or unsafe");
      Replay;
      Fence;
      if Last in Started | Sealed | Removing then
         Recover;
         return Result;
      end if;
      Require (Protected_SHA256 = "" or else (for some P of Points => P.Hash = Protected_SHA256),
               "unknown protected recovery point");
      Result.Retained := Points.Last_Index;
      if not Points.Is_Empty then
         Require (Now >= Points.Last_Element.Stamp, "clock moved backwards");
         Check_Point (Points.Last_Element, Id (Points.Last_Element));
      end if;
      if Mode /= Prune and then (Mode = Tick or else Points.Last_Index <= Keep) and then (Points.Is_Empty or else
        Now - Points.Last_Element.Stamp >= Long_Long_Integer (Interval))
      then
         Result.State := Due;
         Result.Leaf := U (Leaf (Now));
         if Mode = Tick then
            Require (not D.Exists (Parent & "/" & Leaf (Now)) and then
                     not D.Exists (Parent & "/pending-" & Leaf (Now)) and then
                     not Hostkit.Fs.Is_Link (Parent & "/" & Leaf (Now)) and then
                     not Hostkit.Fs.Is_Link (Parent & "/pending-" & Leaf (Now)), "backup name already occupied");
            Record_Event (Started, (Now, Null_Unbounded_String), True);
            Result.SHA256 := U (Publish (Parent, Leaf (Now), Stage, Seal'Access));
            Check_Point (Pending, Id (Pending));
            Record_Event (Committed, Pending, True);
            Result.State := Published;
            Result.Retained := Points.Last_Index;
         end if;
         return Result;
      end if;
      if Mode /= Tick and then Points.Last_Index > Keep then
         for Index in 1 .. Points.Last_Index - Keep loop
            if Points (Index).Hash /= Protected_SHA256 then
               Check_Point (Points (Index), Id (Points (Index)));
               declare
                  Victim : constant Point := Points.Element (Index);
               begin
                  Retire (Victim);
               end;
               return Result;
            end if;
         end loop;
      end if;
      Require (Mode /= Prune, "no eligible retirement");
      return Result;
   end Run_Once;

   function Portfolio
     (Sources : Bindings; Inputs : Requirements; Runner, Parent, State : String;
      Now : Timestamp; Interval, Keep : Positive; Mode : Action := Preview;
      Approval : String := ""; Protected_SHA256 : String := "") return Report is
      function Stage (Pending : String) return Inventory is
        (Stage_Portfolio (Sources, Inputs, Runner, Parent & "/" & Pending));
      procedure Validate is null;
   begin
      return Run_Once (Sources, Parent, State, "isolated-portfolio", Now, Interval, Keep, Mode, Approval,
                       Protected_SHA256, Stage'Access, Validate'Access);
   end Portfolio;

   function Configured
     (Config_Path, Deployment, UUID_Path : String; Sources : Bindings;
      Now : Timestamp; Mode : Action := Preview; Approval : String := "";
      Protected_SHA256 : String := "") return Report is
      Config : Member;
      Settings : Quality_Manager.Config.Settings;
      Status : R.Operation_Result;
      function Stage (Pending : String) return Inventory is
        (Stage_Configured (Config_Path, Deployment, UUID_Path, Pending, Sources));
      procedure Validate is
         Parent : constant String := To_String (Settings.Production.Backup_Directory);
         Mount : constant String := D.Containing_Directory (Parent);
         Actual : constant String := Run ("/usr/bin/findmnt", "/", [U ("-rn"), U ("-o"), U ("UUID"),
                                                                     U ("--mountpoint"), U (Mount)]);
      begin
         Check_Path (UUID_Path);
         Check_Path (Config_Path);
         Require (Inspect (Config_Path, Configuration, 65_536) = Config, "schedule configuration changed");
         Require (M.Entry_Identity_Of (To_String (Settings.Production.State_Directory)).Volume
                    /= M.Entry_Identity_Of (Parent).Volume and then Mount /= "/" and then Actual'Length = 37
                  and then Actual (Actual'Last) = ASCII.LF
                  and then Inspect (UUID_Path, Configuration, 37).SHA256 = GNAT.SHA256.Digest (Actual)
                  and then Run ("/usr/bin/findmnt", "/", [U ("-rn"), U ("-o"), U ("UUID"),
                                                          U ("--target"), U (Parent)]) = Actual,
                  "missing or unexpected schedule volume");
      end Validate;
   begin
      Check_Path (Config_Path);
      Config := Inspect (Config_Path, Configuration, 65_536);
      Quality_Manager.Config.Load_Production (Config_Path, Deployment, Settings, Status);
      Require (Status.Kind = R.Success and then Settings.Coordinator_Database = Sources (Coordinator).Path
               and then Settings.Quality_Database = Sources (Assessment).Path
               and then Settings.Improve_State = Sources (Improvement).Path, "configuration or binding mismatch");
      return Run_Once (Sources, To_String (Settings.Production.Backup_Directory),
                       To_String (Settings.Production.State_Directory), Deployment, Now,
                       Settings.Production.Backup_Interval_Seconds, Settings.Production.Retained_Recovery_Points,
                       Mode, Approval, Protected_SHA256, Stage'Access, Validate'Access);
   end Configured;
end Schedule;
