with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Unbounded;
with Quality_Manager.Results;

--  Candidate-owned, versioned inventory of release outputs and applicable proof units.
package Quality_Manager.Release_Policy is
   File_Name : constant String := "quality-manager-release.json";
   Inventory_Limit_Error : exception;
   type Inventory_Limits is record
      Maximum_Depth          : Positive := 64;
      Maximum_Files          : Positive := 100_000;
      Maximum_Path_Bytes     : Positive := 8 * 1_024 * 1_024;
      Maximum_Manifest_Bytes : Positive := 16 * 1_024 * 1_024;
      Maximum_Hash_Bytes     : Positive := 1_024 * 1_024 * 1_024;
   end record;
   type Artifact_Kind is (Intermediate, Generated_Source, Library, Executable, Distributable);
   type Artifact is record
      Kind : Artifact_Kind;
      Path : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   package Artifact_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Artifact);
   type Proof_Unit is record
      Source : Ada.Strings.Unbounded.Unbounded_String;
      Report : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   package Unit_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Proof_Unit);
   type Inventory is record
      Project   : Ada.Strings.Unbounded.Unbounded_String;
      Artifacts : Artifact_Vectors.Vector;
      Units     : Unit_Vectors.Vector;
      Digest    : Ada.Strings.Unbounded.Unbounded_String;
      Limits    : Inventory_Limits;
   end record;
   procedure Load (Root : String; Item : out Inventory; Result : out Results.Operation_Result);
   function Valid_Proof (Root : String; Item : Inventory) return Boolean;
   --  Bounded, no-follow regular-file read. Invalid or missing evidence raises Data_Error.
   function Read_Regular_File (Path : String) return String;
   function Safe_Relative_Path (Path : String) return Boolean;
end Quality_Manager.Release_Policy;
