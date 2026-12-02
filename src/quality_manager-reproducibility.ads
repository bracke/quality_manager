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
      Limits : Quality_Manager.Release_Policy.Inventory_Limits := (others => <>));
   --  Hash exactly the source inventory at Root, including authored files in obj/lib/bin.
end Quality_Manager.Reproducibility;
