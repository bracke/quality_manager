with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.SHA256;
with Quality_Manager.Frames;
with Quality_Manager.Release_Policy;

package body Quality_Manager.Backlog is
   function Enabled return Boolean is (Ada.Environment_Variables.Exists ("QM_BACKLOG"));
   function Path return String is (Ada.Environment_Variables.Value ("QM_BACKLOG"));
   function Pending_Work (Item : Snapshot) return Boolean is
     (for some Flag of Item.Active => Flag);
   function May_Inspect (Item : Snapshot; Id : Project) return Boolean is
     (if Pending_Work (Item) then Item.Active (Id)
      else Item.Pending (Id) or else Item.Findings.Is_Empty);
   function Carry_Forward (Proof : Coverage_Proof; Source, Data : String) return String is
      Prefix : constant String := ASCII.LF & "source_fingerprint=";
      Lines : constant String := ASCII.LF & Data & ASCII.LF;
      First : constant Natural := Ada.Strings.Fixed.Index (Lines, Prefix & Proof.Baseline & ASCII.LF);
      Start : constant Positive := First + Prefix'Length;
   begin
      if First = 0 or else Proof.Applied /= Source or else Proof.Baseline = Source
        or else GNAT.SHA256.Digest (Data) /= Proof.Report
        or else Ada.Strings.Fixed.Index (Lines, Prefix) /= First
        or else Ada.Strings.Fixed.Index (Lines, Prefix, Start) /= 0
      then return ""; end if;
      return Lines (2 .. Start - 1) & Source & Lines (Start + 16 .. Lines'Last)
        & "documentation_predecessor=" & Proof.Baseline & ":" & Proof.Report & ASCII.LF;
   end Carry_Forward;

   function Needs_Assessment (Item : Snapshot; Id : Project; Source : String) return Boolean is
     (May_Inspect (Item, Id) and then
        (case Item.Required (Id) is
            when Full => True,
            when Source_Only => Item.Assessed (Id) /= Source,
            when Hold => False));
   function May_Repair (Item : Snapshot; Id : Project; Key : String) return Boolean is
     (May_Inspect (Item, Id) and then Item.Findings.Contains (Key));
   function Key_Of (Id : Project; Indicator : String; Identity : String) return String is
     (Character'Val (48 + Id) & Indicator & GNAT.SHA256.Digest (Identity));

   function Retain (Previous, Current : Keys.Set; Unavailable : Keys.Set; Busy : Boolean) return Keys.Set is
      Kept : Keys.Set;
   begin
      for Key of Previous loop
         if Current.Contains (Key) or else Unavailable.Contains (Key (Key'First .. Key'First + 6)) then
            Kept.Include (Key);
         end if;
      end loop;
      if Kept.Is_Empty and then (not Busy or else Previous.Is_Empty) then return Current; end if;
      --  A live dispatch can outlast the assessment that removed its finding.
      if Kept.Is_Empty and then Busy then return Previous; end if;
      return Kept;
   end Retain;

   function Encode (Item : Snapshot) return String is
      Data : Unbounded_String;
      procedure Put (Value : String) is
      begin
         Frames.Put (Data, Value);
      end Put;
   begin
      Put ("phase12-backlog-v3");
      for Id in Project loop
         Put (Item.Active (Id)'Image);
         Put (Item.Pending (Id)'Image);
         Put (Item.Latest (Id)'Image);
         Put (Item.Required (Id)'Image);
         Put (Item.Assessed (Id));
         Put (Item.Documentation (Id).Baseline);
         Put (Item.Documentation (Id).Applied);
         Put (Item.Documentation (Id).Report);
      end loop;
      Put (Item.Coverage'Image);
      Put (Item.Audit'Image);
      for Key of Item.Findings loop Put (Key); end loop;
      return GNAT.SHA256.Digest (To_String (Data)) & To_String (Data);
   end Encode;

   function Decode (Data : String) return Snapshot is
      Cursor : Positive := Data'First + 64;
      function Take return String is (Frames.Take (Data, Cursor));
      Item : Snapshot;
      Legacy, Has_Proofs : Boolean;
   begin
      if Data'Length < 65 or else Data (Data'First .. Cursor - 1) /= GNAT.SHA256.Digest (Data (Cursor .. Data'Last))
      then raise Constraint_Error with "invalid backlog snapshot"; end if;
      declare
         Version : constant String := Take;
      begin
         Legacy := Version = "phase12-backlog-v1";
         Has_Proofs := Version = "phase12-backlog-v3";
         if not Legacy and then not Has_Proofs and then Version /= "phase12-backlog-v2" then
            raise Constraint_Error with "unknown backlog snapshot";
         end if;
      end;
      for Id in Project loop
         Item.Active (Id) := Boolean'Value (Take);
         Item.Pending (Id) := Boolean'Value (Take);
         Item.Latest (Id) := Positive'Value (Take);
         if not Legacy then
            Item.Required (Id) := Evidence_Need'Value (Take);
            Item.Assessed (Id) := Take;
            if Has_Proofs then
               Item.Documentation (Id).Baseline := Take;
               Item.Documentation (Id).Applied := Take;
               Item.Documentation (Id).Report := Take;
            end if;
         end if;
      end loop;
      Item.Coverage := Boolean'Value (Take);
      Item.Audit := Boolean'Value (Take);
      while Cursor <= Data'Last loop
         declare
            Key : constant String := Take;
         begin
            if Key'Length /= 71 or else Key (Key'First) not in '1' .. '5' then
               raise Constraint_Error with "invalid backlog key";
            end if;
            Item.Findings.Insert (Key);
         end;
      end loop;
      return Item;
   end Decode;

   function Load return Snapshot is
     (Decode (Release_Policy.Read_Regular_File (Path)));
end Quality_Manager.Backlog;
