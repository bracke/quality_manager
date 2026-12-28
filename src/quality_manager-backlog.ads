with Ada.Containers.Indefinite_Ordered_Sets;

--  Freeze the identities of existing findings across all enrolled projects.
--  A verification run can remove entries but cannot enlarge the current set.
package Quality_Manager.Backlog is
   subtype Project is Positive range 1 .. 5;
   type Flags is array (Project) of Boolean;
   type Runs is array (Project) of Natural;
   package Keys is new Ada.Containers.Indefinite_Ordered_Sets (String);
   type Evidence_Need is (Full, Source_Only, Hold);
   type Requirements is array (Project) of Evidence_Need;
   subtype Fingerprint is String (1 .. 16);
   type Sources is array (Project) of Fingerprint;
   type Coverage_Proof is record
      Baseline, Applied : Fingerprint := [others => ' '];
      Report : String (1 .. 64) := [others => ' '];
   end record;
   type Proofs is array (Project) of Coverage_Proof;
   type Snapshot is record
      Documentation : Proofs;
      Required : Requirements := [others => Full];
      Assessed : Sources := [others => [others => ' ']];
      Active, Pending : Flags := [others => False];
      Latest : Runs := [others => 0];
      Findings : Keys.Set;
      Coverage, Audit : Boolean := False;
   end record;
   function Carry_Forward (Proof : Coverage_Proof; Source, Data : String) return String;
   --  Preserve measured counts and the previous report digest for an exact integrated document change.
   function Needs_Assessment (Item : Snapshot; Id : Project; Source : String) return Boolean;
   function Pending_Work (Item : Snapshot) return Boolean;
   function May_Inspect (Item : Snapshot; Id : Project) return Boolean;
   function May_Repair (Item : Snapshot; Id : Project; Key : String) return Boolean;
   function Key_Of (Id : Project; Indicator : String; Identity : String) return String;
   function Retain (Previous, Current : Keys.Set; Unavailable : Keys.Set; Busy : Boolean) return Keys.Set;
   function Encode (Item : Snapshot) return String;
   function Decode (Data : String) return Snapshot;
   function Enabled return Boolean;
   function Path return String;
   function Load return Snapshot;
end Quality_Manager.Backlog;
