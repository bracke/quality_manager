with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Results;

--  Versioned coordinator view of host and model capabilities.
package Quality_Manager.Resources is
   subtype Amount is Interfaces.Unsigned_64;
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   type Measurement is record
      Known : Boolean := False;
      Value : Amount := 0;
   end record;
   --  @field Known True only for an authoritative observation.
   --  @field Value Bytes, processor count or utilization percent.

   type Snapshot is record
      Version : Natural := 0;
      Root, Model_Id : Text;
      Observed : Amount := 0;
      Memory, Disk, Processors, CPU_Percent, Model_Bytes : Measurement;
   end record;
   --  @field Version Supported capability contract.
   --  @field Root Canonical workspace path.
   --  @field Model_Id Digest of the model and execution settings or empty for host-only work.
   --  @field Observed UTC seconds of the host observation.
   --  @field Memory Available host bytes.
   --  @field Disk Available bytes on the workspace volume.
   --  @field Processors Usable processors from the host affinity mask.
   --  @field CPU_Percent Measured utilization, unknown until sampled.
   --  @field Model_Bytes Model and session estimate, unknown without validated plans.

   function Validate (Value : Snapshot; Root, Model_Id : String) return Results.Operation_Result;
   --  @param Value Producer observation.
   --  @param Root Independently expected canonical workspace.
   --  @param Model_Id Independently expected execution identity.
   --  @return Structural result only. Unknown measurements still require deferral.
end Quality_Manager.Resources;
