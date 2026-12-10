with Ada.Strings.Unbounded;

--  Baseline inputs are references for an independent verifier, never a success claim.
package Phase12_Baseline is
   type Producer_Id is (Quality_Manager, Ada_Quality, Ada_Quality_Summary, Improve, Model_Runner);
   type Revision_List is array (Producer_Id) of Ada.Strings.Unbounded.Unbounded_String;
   type Bindings is record
      Revisions : Revision_List;
      Model_Runner_Reference : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   function Name (Producer : Producer_Id) return String;
   --  Return the fixed repository name; inputs cannot choose executable or repository paths.

   function Parse (Text : String) return Bindings;
   --  Read the exact version-1 proof envelope, refusing extensions and caller-supplied verdicts.
   --  This validates only the envelope. It supplies no verification outcome.

   type Coverage_Counts is record
      Covered : Natural;
      Total : Positive;
   end record;
   --  Parsed measurement counts; these grant no qualification authority.
   --  @field Covered Covered production lines.
   --  @field Total Complete nonempty emitted production-line inventory.

   function Read_Coverage
     (Text, Source_Fingerprint, Toolchain_Fingerprint : String) return Coverage_Counts;
   --  Validate a source-bound gcov-production-lines-v3 summary and its unchanged 90-percent floor.
   --  Expected identities must come from the independent verifier, never from the proof envelope.
   --  This reads measurement evidence; it does not perform a measurement or qualify other gates.
end Phase12_Baseline;
