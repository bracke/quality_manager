with Ada.Strings.Unbounded;
with Quality_Manager.Config;
with Quality_Manager.Results;

--  Supported read-only deployment environment inspection contract.
package Quality_Manager.Deployment is
   --  Read-only deployment inspection; an accepted observation grants no operational authority.

   type Tool_Role is (Quality, Summary, Improve, Runner, Native_Evidence);
   --  Independently bound executable roles.
   --  @enum Quality Authoritative Ada Quality owner.
   --  @enum Summary Read-only Ada Quality Summary reporting owner.
   --  @enum Improve Improvement planning and state owner.
   --  @enum Runner Native execution owner.
   --  @enum Native_Evidence Read-only native evidence SDK adapter.

   type Digest_Array is array (Tool_Role) of Ada.Strings.Unbounded.Unbounded_String;
   --  Exact SHA-256 identities selected independently of the inspected executables.

   type Expectations is record
      Deployment_Identity : Ada.Strings.Unbounded.Unbounded_String;
      Coordinator_Identity : Ada.Strings.Unbounded.Unbounded_String;
      Quality_Identity : Ada.Strings.Unbounded.Unbounded_String;
      Improve_Identity : Ada.Strings.Unbounded.Unbounded_String;
      Executable_SHA256 : Digest_Array;
   end record;
   --  Operator-selected identities; missing values cannot establish a complete environment.
   --  @field Deployment_Identity Exact intended installation identity.
   --  @field Coordinator_Identity Exact persistent coordinator UUID.
   --  @field Quality_Identity Exact persistent Ada Quality UUID.
   --  @field Improve_Identity Exact persistent Improve state UUID.
   --  @field Executable_SHA256 Exact qualified executable bytes for every role.

   type Observation is private;
   --  Only successful inspection constructs an accepted observation.

   type Improve_Identity_Probe is access procedure
     (Path : String; Identity : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Supported owner adapter boundary for read-only Improve state identity inspection.
   --  @param Path Existing configured state carrier.
   --  @param Identity Owner-authenticated persistent UUID.
   --  @param Result Missing or incompatible state remains a refusal.

   procedure Inspect
     (Settings : Quality_Manager.Config.Settings; Expected : Expectations;
      Value : out Observation; Result : out Quality_Manager.Results.Operation_Result;
      Improve_Probe : Improve_Identity_Probe := null;
      Wait_For_Quality : Boolean := True; Status_Project : Natural := 0);
   --  Inspect paths, permissions, executable identities and supported owner contracts without mutation.
   --  @param Status_Project Probe this project's Improve status for a repair, or zero for portfolio inspection.
   --  @param Wait_For_Quality Allow the quality identity probe to wait for a database writer.
   --  @param Settings Complete B01 production settings.
   --  @param Expected Independently selected deployment, database and executable identities.
   --  @param Value Complete accepted observation, or an empty observation on refusal.
   --  @param Result Normalized missing, incompatible, identity or permission failure.
   --  @param Improve_Probe Supported read-only owner identity adapter; absent cannot qualify deployment.

   function Accepted (Value : Observation) return Boolean;
   --  Whether every mandatory environment check passed.
   --  @param Value Inspection output.
   --  @return False for missing or incomplete observations.

   function Fingerprint (Value : Observation) return String;
   --  Return the exact input/evidence binding of a complete observation.
   --  @param Value Inspection output.
   --  @return Empty for a refused or incomplete observation.

private
   function Digest (Path : String) return String;
   type Observation is record
      Valid : Boolean := False;
      Input_SHA256 : Ada.Strings.Unbounded.Unbounded_String;
   end record;
end Quality_Manager.Deployment;
