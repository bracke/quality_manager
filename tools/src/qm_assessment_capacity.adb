with Ada.Calendar.Conversions;
with Ada.Command_Line;
with Ada.Text_IO;
with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Serializers;
with Quality_Manager.Config;
with Quality_Manager.Release_Policy;
with Quality_Manager.Resources.Estimates;
with Quality_Manager.Resources.Native;
with Quality_Manager.Results;

--  Independent host measurements only. No signing, admission, reservations or job dispatch.
procedure QM_Assessment_Capacity is
   package C renames Ada.Command_Line;
   package R renames Quality_Manager.Resources;
   package E renames R.Estimates;
   package Q renames Quality_Manager.Results;
   use type Q.Result_Kind;
   use type R.Amount;
   Settings : Quality_Manager.Config.Settings;
   Status : Q.Operation_Result;
   Sample : R.Snapshot;
   Report : Jsonlib.Documents.Document;
   Scratch : R.Amount;
   Workers : Positive;
   Refused : exception;

   function Hash return String is
     (GNAT.SHA256.Digest (Quality_Manager.Release_Policy.Read_Regular_File (C.Argument (1))));

   procedure Check is
   begin
      if Status.Kind /= Q.Success then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Q.Message (Status));
         raise Refused;
      end if;
   end Check;

   procedure Number (Key : String; Value : R.Amount) is
   begin
      Report.Set_Member (Report.Root, Key, Report.New_Integer (Long_Long_Integer (Value)));
   end Number;

   procedure Text (Key, Value : String) is
   begin
      Report.Set_Member (Report.Root, Key, Report.New_String (Value));
   end Text;
begin
   C.Set_Exit_Status (C.Failure);
   if C.Argument_Count /= 5 then
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error, "usage: qm_assessment_capacity CONFIG DEPLOYMENT ROOT SCRATCH_BYTES WORKERS");
      return;
   end if;
   if C.Argument (4) = "" or else C.Argument (5) = "" or else
     (for some Ch of C.Argument (4) => Ch not in '0' .. '9') or else
     (for some Ch of C.Argument (5) => Ch not in '0' .. '9')
   then
      raise Constraint_Error;
   end if;
   Scratch := R.Amount'Value (C.Argument (4));
   Workers := Positive'Value (C.Argument (5));
   if Scratch = 0 or else Scratch > R.Amount (Long_Long_Integer'Last) then raise Constraint_Error; end if;
   declare
      Before : constant String := Hash;
   begin
      Quality_Manager.Config.Load_Production (C.Argument (1), C.Argument (2), Settings, Status);
      Check;
      R.Native.Sample (C.Argument (3), Settings.Production.Resource_Sampling_Seconds, Sample, Status);
      Check;
      Status := R.Validate (Sample, C.Argument (3), "");
      Check;
      if Before /= Hash then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "configuration changed during sampling");
         return;
      end if;
      declare
         Budget : constant E.Estimate := E.Evaluate
           (Settings.Production, Sample, C.Argument (3), "",
            R.Amount (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)),
            E.Assessment, (True, Scratch), Workers);
      begin
         Status := Budget.Result;
         if Status.Kind not in Q.Success | Q.Resource_Limit then Check; end if;
         Report.Set_Root (Report.New_Object);
         Number ("schema_version", 1);
         Text ("kind", "assessment-capacity");
         Text ("config_sha256", Before);
         Text ("root", C.Argument (3));
         Number ("interval", R.Amount (Settings.Production.Resource_Sampling_Seconds));
         Number ("observed", Sample.Observed);
         Number ("memory", Sample.Memory.Value);
         Number ("disk", Sample.Disk.Value);
         Number ("processors", Sample.Processors.Value);
         Number ("cpu", Sample.CPU_Percent.Value);
         Number ("scratch", Scratch);
         Number ("workers", R.Amount (Workers));
         Text ("result", Status.Kind'Image);
         Ada.Text_IO.Put_Line (Jsonlib.Serializers.To_String (Report));
         Check;
      end;
   end;
   C.Set_Exit_Status (C.Success);
exception
   when Refused => null;
   when Constraint_Error =>
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "invalid or out-of-range resource quantity");
end QM_Assessment_Capacity;
