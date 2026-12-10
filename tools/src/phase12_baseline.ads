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
end Phase12_Baseline;
