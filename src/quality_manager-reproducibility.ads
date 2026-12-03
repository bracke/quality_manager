with Ada.Strings.Unbounded;
with Quality_Manager.Results;
with Quality_Manager.Identities;
with Quality_Manager.Release_Policy;

--  Prepares isolated source copies and computes deterministic build manifests.
package Quality_Manager.Reproducibility is
   procedure Prepare_Clean_Workspace
     (Source    : String;
      Operation : Quality_Manager.Identities.Operation_Id;
      Workspace : out Ada.Strings.Unbounded.Unbounded_String;
      Result    : out Quality_Manager.Results.Operation_Result;
      Copy_Source : Boolean := True;
      Limits : Quality_Manager.Release_Policy.Inventory_Limits := (others => <>));

   procedure Remove_Workspace
     (Workspace : String;
      Operation : Quality_Manager.Identities.Operation_Id;
      Result    : out Quality_Manager.Results.Operation_Result);

   procedure Artifact_Manifest
     (Root : String;
      Inventory : Quality_Manager.Release_Policy.Inventory;
      Digest : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);

   procedure Source_Manifest
     (Source, Root : String;
      Digest : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result;
      Limits : Quality_Manager.Release_Policy.Inventory_Limits := (others => <>);
      Inventory : Quality_Manager.Release_Policy.Inventory := (others => <>));
   --  Enumerate Root independently. Original files and undeclared additions are hashed, including Ada source
   --  in build directories. Only declared outputs/proof reports and non-source build intermediates may be added.
end Quality_Manager.Reproducibility;
