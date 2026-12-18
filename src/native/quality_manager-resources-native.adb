with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with Hostkit.Host;
with Hostkit.Metadata;
with Model_Runner.Platform;
with Model_Runner.Errors;

package body Quality_Manager.Resources.Native is
   use Results;
   use type Amount;
   package M renames Model_Runner.Memory;
   use type M.Plan;
   use type M.Session_Plan;

   procedure Observe (Root : String; Value : out Snapshot; Result : out Operation_Result) is
      use type Ada.Directories.File_Kind;
      Mask : Hostkit.Host.Processor_Set;
      Count : Amount := 0;
      Memory : Amount;
      Disk : Hostkit.Metadata.Volume_Capacity;
   begin
      Value := (others => <>);
      if Root = "" or else Root (Root'First) /= '/' or else (for some C of Root => C = ASCII.NUL)
        or else GNAT.OS_Lib.Normalize_Pathname (Root, Resolve_Links => True) /= Root
        or else not Ada.Directories.Exists (Root) or else Ada.Directories.Kind (Root) /= Ada.Directories.Directory
      then
         Result := Make_Result (Invalid_Request, "expected canonical workspace directory");
         return;
      end if;
      Value.Version := 1;
      Value.Root := To_Unbounded_String (Root);
      Value.Observed := Amount (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
      Memory := Model_Runner.Platform.Available_Memory;
      if Memory > 0 then Value.Memory := (True, Memory); end if;
      Disk := Hostkit.Metadata.Volume_Capacity_Of (Root);
      if Disk.Available and then Disk.Free_Bytes >= 0 and then Disk.Free_Bytes <= Disk.Capacity_Bytes then
         Value.Disk := (True, (if Disk.Read_Only_Known and then Disk.Read_Only then 0 else Amount (Disk.Free_Bytes)));
      end if;
      if Hostkit.Host.Usable_Processors (Mask) then
         for Usable of Mask loop
            if Usable then Count := Count + 1; end if;
         end loop;
         if Count > 0 then Value.Processors := (True, Count); end if;
      end if;
      Result := Validate (Value, Root, "");
   exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error | Constraint_Error =>
         Value := (others => <>);
         Result := Make_Result (Temporarily_Unavailable, "host observation unavailable");
   end Observe;

   procedure Sample
     (Root : String; Seconds : Positive; Value : out Snapshot; Result : out Operation_Result) is separate;

   procedure Attach
     (Value : in out Snapshot; Expected_Id, Producer_Id : String;
      Model : M.Plan; Session : M.Session_Plan; Result : out Operation_Result) is
      Copy : Snapshot := Value;
      Checked : M.Plan := Model;
      Runtime : M.Session_Plan := Session;
      Status : Model_Runner.Errors.Error_Info;
      Total : Amount;
   begin
      Result := Validate (Value, To_String (Value.Root), "");
      if Result.Kind /= Success then return; end if;
      if Expected_Id = "" or else Expected_Id /= Producer_Id then
         Result := Make_Result (Integrity_Error, "model capability identity mismatch");
         return;
      end if;
      Result := Make_Result (Not_Ready, "missing or invalid model memory plans");
      if not Model.Valid or else not Session.Valid then return; end if;
      M.Finalize_Plan (Checked, Status);
      if not Model_Runner.Errors.Is_Ok (Status) or else Checked /= Model then return; end if;
      M.Finalize_Session_Plan (Runtime, Status);
      if not Model_Runner.Errors.Is_Ok (Status) or else Runtime /= Session or else Session.Total_Resident = 0
        or else Model.Total_Resident > Amount'Last - Model.File_Backed_Bytes
      then return; end if;
      Total := Model.Total_Resident + Model.File_Backed_Bytes;
      if Total = 0 or else Total > Amount'Last - Session.Total_Resident then return; end if;
      Copy.Model_Id := To_Unbounded_String (Producer_Id);
      Copy.Model_Bytes := (True, Total + Session.Total_Resident);
      Result := Validate (Copy, To_String (Value.Root), Expected_Id);
      if Result.Kind = Success then Value := Copy; end if;
   end Attach;
end Quality_Manager.Resources.Native;
