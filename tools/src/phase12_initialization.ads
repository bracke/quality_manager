with Ada.Strings.Unbounded;

--  Checks the committed B06 producer and its independently captured native audit.
package Phase12_Initialization is
   --  Independently checks the exact qualified B06 owner receipt; no native completion or operational authority.

   type Binding is record
      Revision, Manifest, Source_Fingerprint : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   --  Values retained for the bounded document audit.
   --  @field Revision Exact committed qualified owner revision.
   --  @field Manifest Immutable qualified evidence manifest digest.
   --  @field Source_Fingerprint Complete measured production source fingerprint.

   function Verify (Proof : String; Expected_SHA256 : String := "") return Binding;
   --  Validate the protected compact proof, retained artifacts and exact current owning source bytes.
   --  @param Proof Fixed programme-local qualified owner reference.
   --  @param Expected_SHA256 Frozen proof digest, required by an admitted verification profile.
   --  @return Independently checked document-audit binding.

   procedure Verify_Audit (Proof, Expected_SHA256 : String);
   --  Check the captured document's qualified source references and explicit operational limitations.
   --  @param Proof Fixed protected qualified owner reference.
   --  @param Expected_SHA256 Exact proof digest frozen in the native profile.
end Phase12_Initialization;
