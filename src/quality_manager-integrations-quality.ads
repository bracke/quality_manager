with Ada.Strings.Unbounded;
with Ada.Containers.Vectors;
with Quality_Manager.Identities;
with Quality_Manager.Integrations.JSON_CLI;
with Quality_Manager.Integrations.Processes;
with Quality_Manager.Results;

--  Adapts Ada Quality inventory, assessment, and comparison operations.
package Quality_Manager.Integrations.Quality is
   --  Public contract for this Quality Manager unit.
   type Adapter is private;
   --  Adapter domain value.

   procedure Initialize
     (Item              : out Adapter;
      Executable        : String;
      Database_Path     : String;
      Working_Directory : String := "";
      Policy_Path       : String := "";
      Assessment_Timeout_Seconds : Positive := 3_600);
   --  Perform Initialize.
   --  @param Item Item.
   --  @param Executable Executable.
   --  @param Database_Path Database Path.
   --  @param Working_Directory Working Directory.
   --  @param Policy_Path Policy Path.
   --  @param Assessment_Timeout_Seconds Process deadline for starting or recovering an assessment.

   procedure Resolve_Database_Identity
     (Item     : Adapter;
      Identity : out Ada.Strings.Unbounded.Unbounded_String;
      Result   : out Quality_Manager.Results.Operation_Result;
      Wait_For_Quality : Boolean := True);
   --  Perform Resolve Database Identity.
   --  @param Wait_For_Quality Return temporary unavailability immediately on contention when False.
   --  @param Item Item.
   --  @param Identity Identity.
   --  @param Result Result.

   package Project_Vectors is new Ada.Containers.Vectors
     (Positive, Quality_Manager.Identities.Project_Key, Quality_Manager.Identities.Equal);
   --  Ephemeral eligible observations; the authoritative registry remains in Ada Quality.

   procedure Discover_Eligible
     (Item : Adapter; Root, Expected_Database_Identity : String;
      Projects : out Project_Vectors.Vector;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Request explicit read-only discovery and intersect it with complete authoritative eligibility.
   --  @param Item Configured owner adapter.
   --  @param Root Explicit root passed to the existing owner discovery engine.
   --  @param Expected_Database_Identity Independently selected canonical persistent owner UUID.
   --  @param Projects Complete eligible observations; empty on any refusal.
   --  @param Result Contract, identity and invocation outcome; no implicit writable fallback.

   procedure List_Projects (Item : Adapter; Result : out JSON_CLI.Response);
   --  Perform List Projects.
   --  @param Item Item.
   --  @param Result Result.
   procedure Inspect_Project (Item : Adapter; Project : String; Result : out JSON_CLI.Response);
   --  Perform Inspect Project.
   --  @param Item Item.
   --  @param Project Project.
   --  @param Result Result.
   procedure Plan_Check
     (Item : Adapter; Project, Profile : String; Reuse_Unchanged : Boolean; Result : out JSON_CLI.Response);
   --  Perform Plan Check.
   --  @param Item Item.
   --  @param Project Project.
   --  @param Profile Profile.
   --  @param Reuse_Unchanged Reuse Unchanged.
   --  @param Result Result.
   procedure Run_Check
     (Item : Adapter; Project, Profile : String; Reuse_Unchanged : Boolean; Result : out JSON_CLI.Response);
   --  Perform Run Check.
   --  @param Item Item.
   --  @param Project Project.
   --  @param Profile Profile.
   --  @param Reuse_Unchanged Reuse Unchanged.
   --  @param Result Result.
   procedure Read_Assessment (Item : Adapter; Run : Positive; Result : out JSON_CLI.Response);
   --  Perform Read Assessment.
   --  @param Item Item.
   --  @param Run Run.
   --  @param Result Result.
   procedure Compare (Item : Adapter; Baseline, Current : Positive; Result : out JSON_CLI.Response);
   --  Perform Compare.
   --  @param Item Item.
   --  @param Baseline Baseline.
   --  @param Current Current.
   --  @param Result Result.
   procedure Check_Environment (Item : Adapter; Project : String; Result : out JSON_CLI.Response);
   --  Perform Check Environment.
   --  @param Item Item.
   --  @param Project Project.
   --  @param Result Result.

private
   type Adapter is record
      Assessment_Timeout_Seconds : Positive := 3_600;
      Executable        : Ada.Strings.Unbounded.Unbounded_String;
      Database_Path     : Ada.Strings.Unbounded.Unbounded_String;
      Policy_Path       : Ada.Strings.Unbounded.Unbounded_String;
      Working_Directory : Ada.Strings.Unbounded.Unbounded_String;
      Environment       : Processes.String_Vectors.Vector;
   end record;
end Quality_Manager.Integrations.Quality;
