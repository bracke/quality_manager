with Quality_Manager.Results;

--  Creates independently verifiable release evidence signatures and SBOMs.
package Quality_Manager.Release_Artifacts is
   procedure Generate_Keypair
     (Private_Key_Path : String;
      Public_Key_Path  : String;
      Result           : out Quality_Manager.Results.Operation_Result);

   procedure Sign
     (Artifact_Path    : String;
      Private_Key_Path : String;
      Result           : out Quality_Manager.Results.Operation_Result);

   procedure Write_Signed
     (Artifact_Path, Private_Key_Path, Expected_Public_SHA256, Content : String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Create a new artifact and detached signature over exact caller bytes with the pinned key.

   procedure Verify
     (Artifact_Path   : String;
      Public_Key_Path : String;
      Result          : out Quality_Manager.Results.Operation_Result);

   procedure Verify_Exact
     (Artifact_Path   : String;
      Public_Key_Path : String;
      Expected_Public_SHA256, Expected_Artifact_SHA256 : String;
      Result          : out Quality_Manager.Results.Operation_Result);
   --  Require both the full public file SHA-256 and exact artifact digest during verification.

   procedure Generate_SBOM
     (Manifest_Path : String;
      Output_Path   : String;
      Result        : out Quality_Manager.Results.Operation_Result);
end Quality_Manager.Release_Artifacts;
