with Ada.Text_IO;
with Ada.Real_Time;

separate (Quality_Manager.Resources.Native)
procedure Sample
  (Root : String; Seconds : Positive; Value : out Snapshot; Result : out Operation_Result)
is
   use type Ada.Real_Time.Time;
   use type Hostkit.Host.Processor_Set;
   subtype CPU is Natural range Hostkit.Host.Processor_Set'Range;
   type Counters is array (1 .. 8) of Amount;
   type Readings is array (CPU) of Counters;
   Before, After : Readings;
   Mask, Current : Hostkit.Host.Processor_Set;
   First, Last : Snapshot;
   Elapsed, Idle, Difference, Count : Amount := 0;
   Unavailable : exception;

   procedure Read (Data : out Readings) is
      use Ada.Text_IO;
      File : File_Type;
      Seen : Hostkit.Host.Processor_Set := [others => False];
      Buffer : String (1 .. 512);
      Length, Pos, Index : Natural;
      function Number return Amount is
         Start : Natural;
      begin
         while Pos <= Length and then Buffer (Pos) = ' ' loop Pos := Pos + 1; end loop;
         Start := Pos;
         while Pos <= Length and then Buffer (Pos) in '0' .. '9' loop Pos := Pos + 1; end loop;
         if Start = Pos or else (Pos <= Length and then Buffer (Pos) /= ' ') then raise Unavailable; end if;
         return Amount'Value (Buffer (Start .. Pos - 1));
      end Number;
   begin
      Data := [others => [others => 0]];
      Open (File, In_File, "/proc/stat");
      Get_Line (File, Buffer, Length);
      if Length < 4 or else Buffer (1 .. 4) /= "cpu " then raise Unavailable; end if;
      while not End_Of_File (File) loop
         Get_Line (File, Buffer, Length);
         exit when Length < 4 or else Buffer (1 .. 3) /= "cpu";
         Pos := 4;
         Index := Natural (Number);
         if Index in CPU and then Mask (Index) then
            if Seen (Index) then raise Unavailable; end if;
            Seen (Index) := True;
            for Item of Data (Index) loop Item := Number; end loop;
         end if;
      end loop;
      Close (File);
      if Seen /= Mask then raise Unavailable; end if;
   exception
      when others =>
         if Is_Open (File) then Close (File); end if;
         raise;
   end Read;

   function Lower (A, B : Measurement) return Measurement is
     (if A.Known and then B.Known then (True, Amount'Min (A.Value, B.Value)) else (False, 0));
begin
   Value := (others => <>);
   if Seconds > 3_600 then
      Result := Make_Result (Invalid_Request, "invalid sample interval");
      return;
   end if;
   Observe (Root, First, Result);
   if Result.Kind /= Success then return; end if;
   if not Hostkit.Host.Usable_Processors (Mask) then raise Unavailable; end if;
   Read (Before);
   delay until Ada.Real_Time.Clock + Ada.Real_Time.Seconds (Seconds);
   Read (After);
   Observe (Root, Last, Result);
   if Result.Kind /= Success then return; end if;
   if not Hostkit.Host.Usable_Processors (Current) or else Current /= Mask
     or else Last.Observed < First.Observed or else Last.Observed - First.Observed not in
       Amount (Seconds) .. Amount (Seconds + 1)
   then raise Unavailable; end if;
   for I in CPU loop
      if Mask (I) then
         Count := Count + 1;
         if After (I) = Before (I) then raise Unavailable; end if;
         for J in Counters'Range loop
            if After (I) (J) < Before (I) (J) then raise Unavailable; end if;
            Difference := After (I) (J) - Before (I) (J);
            if Difference > Amount'Last / 100 - Elapsed then raise Unavailable; end if;
            Elapsed := Elapsed + Difference;
            if J = 4 then Idle := Idle + Difference; end if;
         end loop;
      end if;
   end loop;
   if Elapsed = 0 or else First.Processors.Value /= Count or else Last.Processors.Value /= Count then
      raise Unavailable;
   end if;
   Value := Last;
   Value.Memory := Lower (First.Memory, Last.Memory);
   Value.Disk := Lower (First.Disk, Last.Disk);
   Value.CPU_Percent := (True, 100 - Idle * 100 / Elapsed);
exception
   when Unavailable | Constraint_Error | Ada.Text_IO.Name_Error | Ada.Text_IO.Use_Error |
     Ada.Text_IO.Device_Error | Ada.Text_IO.End_Error =>
      Value := (others => <>);
      Result := Make_Result (Not_Ready, "defer until a complete CPU interval is available");
end Sample;
