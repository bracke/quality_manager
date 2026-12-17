with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package body Quality_Manager.Resources is
   use Results;
   use type Amount;

   function Validate (Value : Snapshot; Root, Model_Id : String) return Operation_Result is
      function Valid (M : Measurement) return Boolean is (M.Known or else M.Value = 0);
   begin
      if Value.Version /= 1 then
         return Make_Result (Incompatible_Contract, "unknown capability version");
      elsif Root = "" or else Root (Root'First) /= '/' or else Value.Root /= Root or else Value.Model_Id /= Model_Id
        or else (Model_Id /= "" and then
                   (Model_Id'Length /= 64 or else (for some C of Model_Id => C not in '0' .. '9' | 'a' .. 'f')))
      then
         return Make_Result (Integrity_Error, "resource identity mismatch");
      elsif Value.Observed = 0 or else not Valid (Value.Memory) or else not Valid (Value.Disk)
        or else not Valid (Value.Processors) or else not Valid (Value.CPU_Percent)
        or else not Valid (Value.Model_Bytes) or else Value.CPU_Percent.Value > 100
        or else (Value.Processors.Known and then Value.Processors.Value = 0)
        or else (Value.Model_Bytes.Known and then (Model_Id = "" or else Value.Model_Bytes.Value = 0))
      then
         return Make_Result (Invalid_Request, "inconsistent resource measurement");
      end if;
      return Make_Result (Success);
   end Validate;
end Quality_Manager.Resources;
