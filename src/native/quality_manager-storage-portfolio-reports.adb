with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Jsonlib.Serializers;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;
with Quality_Manager.Storage.Portfolio.Algorithms;
with Quality_Manager.Frames;

package body Quality_Manager.Storage.Portfolio.Reports is
   package A renames Algorithms;
   package Q renames Qualification;
   use type AQ.Scope;
   use type Results.Result_Kind;
   use type Model.Work_State;

   function S (V : Text) return String renames To_String;
   function U (V : String) return Text renames To_Unbounded_String;
   function Quote (V : String) return String is ('"' & Jsonlib.Serializers.Escape (V) & '"');
   function Quote (V : Text) return String is (Quote (S (V)));
   function Num (V : Natural) return String is (Ada.Strings.Fixed.Trim (V'Image, Ada.Strings.Both));
   function Flag (V : Boolean) return String is (if V then "true" else "false");

   procedure Check (OK : Boolean; Reason : String := "invalid dependency arguments, see dependencies --help") is
   begin
      if not OK then raise Unavailable with Reason; end if;
   end Check;

   function Number (V : String) return Positive is
      N : constant Positive := Positive'Value (V);
   begin
      Check (V = Num (N));
      return N;
   exception
      when Constraint_Error => raise Unavailable with "expected positive decimal identity";
   end Number;

   function List (Keys : A.Keys.Set) return String is
      Data : Text := U ("[");
   begin
      for Key of Keys loop
         if Length (Data) > 1 then Append (Data, ","); end if;
         Append (Data, Quote (Key));
      end loop;
      return S (Data) & "]";
   end List;

   type Request is record
      Action, Database, Coordinator, Assessment, Registry, Work, Candidate, Receipt : Text;
      Generation, Project, Count : Natural := 0;
      Extra : Contexts (1 .. 255);
   end record;

   function Parse (Args : CLI.Argument_Vectors.Vector) return Request is
      V : Request;
      Cursor : Positive := 1;
      Format : Text;
      function Take return String is
      begin
         Check (Cursor <= Args.Last_Index and then Args.Element (Cursor)'Length in 1 .. 4096);
         Cursor := Cursor + 1;
         return Args.Element (Cursor - 1);
      end Take;
      procedure Set (Field : in out Text) is
      begin
         Check (Length (Field) = 0);
         Field := U (Take);
      end Set;
   begin
      Check (Args.Last_Index <= 1_050);
      V.Action := U (Take);
      declare
         Action : constant String := S (V.Action);
      begin
         Check (Action in "refresh" | "graph" | "show" | "impact" | "verify");
         while Cursor <= Args.Last_Index loop
            declare
               Name : constant String := Take;
            begin
               if Name = "--database" then Set (V.Database);
               elsif Name = "--coordinator" then Set (V.Coordinator);
               elsif Name = "--assessment" then Set (V.Assessment);
               elsif Name = "--registry" then Set (V.Registry);
               elsif Name = "--work" then Set (V.Work);
               elsif Name = "--candidate" then Set (V.Candidate);
               elsif Name = "--qualification" then Set (V.Receipt);
               elsif Name = "--format" then Set (Format); Check (Format = "json");
               elsif Name = "--generation" then Check (V.Generation = 0); V.Generation := Number (Take);
               elsif Name = "--project" then Check (V.Project = 0); V.Project := Number (Take);
               elsif Name = "--context" then
                  Check (Action = "refresh" and then V.Count < V.Extra'Last);
                  V.Count := V.Count + 1;
                  V.Extra (V.Count).Project := Number (Take);
                  V.Extra (V.Count).Kind := AQ.Scope'Value (Take);
                  Check (V.Extra (V.Count).Kind /= AQ.Production);
                  V.Extra (V.Count).Root := U (Take);
               else raise Unavailable with "unsupported dependency option";
               end if;
            end;
         end loop;
         Check (V.Generation in 1 .. Positive'Last - 1 and then Length (V.Database) > 0
                and then Length (V.Coordinator) > 0 and then Length (V.Assessment) > 0
                and then (V.Project > 0) = (Action = "show")
                and then (Length (V.Registry) > 0) = (Action in "refresh" | "impact" | "verify")
                and then (Length (V.Work) > 0) = (Action in "impact" | "verify")
                and then (Length (V.Candidate) > 0) = (Action in "impact" | "verify")
                and then (Length (V.Receipt) > 0) = (Action = "verify"));
      end;
      return V;
   exception
      when Constraint_Error => raise Unavailable with "invalid context or dependency argument";
   end Parse;

   procedure Render_Nodes (Head : Graph; View : A.Analysis; Project : Natural; Data : in out Text) is
      First : Boolean := True;
   begin
      Append (Data, ",""nodes"":[");
      for Node of Head.Nodes loop
         if Project = 0 or else Node.Project.Quality_Project_Id = Project then
            declare
               Id : constant String := A.Key (Node);
               Source : AQ.Inventory renames Node.Source;
               Comma : Boolean := False;
            begin
               if not First then Append (Data, ","); end if;
               First := False;
               Append (Data, "{""key"":" & Quote (Id) & ",""project"":" & Num (Node.Project.Quality_Project_Id)
                       & ",""crate"":" & Quote (Source.Crate) & ",""scope"":" & Quote (Source.Context'Image)
                       & ",""root"":" & Quote (Source.Root) & ",""source"":" & Quote (Source.Source_Identity)
                       & ",""manifest_sha256"":" & Quote (Source.Manifest_SHA256)
                       & ",""lock_sha256"":" & Quote (Source.Lock_SHA256)
                       & ",""closure_sha256"":" & Quote (A.Fingerprint (View, Id)) & ",""dependencies"":[");
               for Edge of Source.Dependencies loop
                  if Comma then Append (Data, ","); end if;
                  Comma := True;
                  Append (Data, "{""target"":" & Quote (A.Target (View, Edge)) & ",""crate"":" & Quote (Edge.Crate)
                          & ",""origin"":" & Quote (Edge.Origin'Image) & ",""direct"":" & Flag (Edge.Direct)
                          & ",""mutable"":" & Flag (Mutable (Edge)) & ",""source"":" & Quote (Edge.Source_Identity)
                          & ",""version"":" & Quote (Edge.Version) & ",""scope"":" & Quote (Edge.Kind'Image) & "}");
               end loop;
               Append (Data, "]}");
            end;
         end if;
      end loop;
      Check (not First, "project absent from requested generation");
      Append (Data, "]");
      if Project = 0 then
         Append (Data, ",""components"":[");
         First := True;
         for Group of A.Components (View) loop
            if not First then Append (Data, ","); end if;
            First := False;
            Append (Data, List (Group));
         end loop;
         Append (Data, "]");
      end if;
   end Render_Nodes;

   procedure Report_Impact (DB : in out Store; V : Request; Head : Graph; View : A.Analysis; Data : in out Text) is
      Work : Schema.Work_Item;
      Candidate : Candidates.Evidence;
      Status : Results.Operation_Result;
      Extra : Contexts (1 .. Head.Nodes.Last_Index);
      Count : Natural := 0;
      Producer : Text;
      Consumers : A.Keys.Set;
      procedure Verify is
         Raw, Document : Text;
         Packet : Q.Request;
         Decision : Q.Decision;
         Now : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64
           (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
      begin
         Read_Qualification (DB, S (V.Receipt), Raw, Status);
         Check (Status.Kind = Results.Success, "missing or corrupt qualification");
         Q.Decode (S (Raw), Packet, Status);
         Check (Status.Kind = Results.Success, "unsupported qualification");
         Q.Evaluate (Packet, Now, Decision, Status);
         Check (Status.Kind = Results.Success and then Decision.Qualified and then Decision.Digest = V.Receipt
                and then Packet.Candidate.Candidate_Id = V.Candidate and then Packet.Candidate.Work_Id = V.Work
                and then (if Work.State = Model.Candidate_Verifying then
                             Candidates.Preserves (Candidate, Packet.Candidate)
                          else Candidate.Qualification_Digest = V.Receipt
                            and then Candidates.Preserves (Packet.Candidate, Candidate)),
                "expired or mismatched candidate qualification");
         Read_Impact (DB, Work.Project, Packet.Gates (Q.Impact), Document, Status);
         Check (Status.Kind = Results.Success, "missing, stale or unfenced impact report");
         declare
            Bytes : constant String := S (Document);
            Cursor : Positive := Bytes'First;
            function Take return String is (Frames.Take (Bytes, Cursor));
         begin
            Check (Take = "portfolio-impact-v2" and then Take'Length > 0 and then Take = S (Head.Coordinator)
                   and then Take = S (Head.Assessment) and then Take = Head.Generation'Image
                   and then Take = S (Head.Snapshot) and then Take = S (Producer)
                   and then Take = A.Fingerprint (View, S (Producer))
                   and then Take = Candidates.Qualification_Binding (Packet.Candidate)
                   and then Take = S (Packet.Policy_Digest) and then Take = Consumers.Length'Image,
                   "impact header mismatch");
            Append (Data, ",""observations"":[");
            for Id of Consumers loop
               Check (Take = Id and then Take = A.Fingerprint (View, Id) and then Take'Length = 64,
                      "consumer binding mismatch");
               if Id /= Consumers.First_Element then Append (Data, ","); end if;
               Append (Data, "{""key"":" & Quote (Id));
               Append (Data, ",""evidence"":" & Quote (Take));
               Append (Data, ",""sha256"":" & Quote (Take) & "}");
               Check (Take'Length > 0 and then Take'Length > 0, "missing observation window");
            end loop;
            Check (Cursor > Bytes'Last, "unexpected consumer evidence");
         end;
         Append (Data, "],""qualification"":" & Quote (V.Receipt)
                 & ",""impact_sha256"":" & Quote (Packet.Gates (Q.Impact).Evidence_Digest)
                 & ",""verified"":true");
      end Verify;
   begin
      Decoding.Read_Work (DB, S (V.Work), Work, Status);
      Check (Status.Kind = Results.Success and then Work.Work_Id = V.Work
             and then Work.State in Model.Candidate_Verifying | Model.Candidate_Qualified | Model.Awaiting_Integration,
             "work has no active candidate for verification");
      Read_Candidate (DB, S (V.Work), Candidate, Status);
      Check (Status.Kind = Results.Success and then Candidate.Candidate_Id = V.Candidate,
             "candidate identity mismatch");
      for Node of Head.Nodes loop
         if Node.Source.Context /= AQ.Production then
            Count := Count + 1;
            Extra (Count) := (Node.Project.Quality_Project_Id, Node.Source.Root, Node.Source.Context);
         elsif Identities.Equal (Work.Project, Node.Project) then
            Producer := U (A.Key (Node));
         end if;
      end loop;
      Check (Length (Producer) > 0, "candidate producer absent from generation");
      Check (Capture (DB, Head.Generation, S (V.Registry), S (V.Assessment), Extra (1 .. Count), False) = Head,
             "superseded generation or changed registry");
      Consumers := A.Lookup (View, S (Producer), True, True);
      Append (Data, ",""work"":" & Quote (V.Work) & ",""candidate"":" & Quote (V.Candidate)
              & ",""producer"":" & Quote (Producer) & ",""manifest_sha256"":" & Quote (Candidate.Manifest_Digest)
              & ",""direct_consumers"":" & List (A.Lookup (View, S (Producer), False, True))
              & ",""mandatory_consumers"":" & List (Consumers));
      if V.Action = "verify" then Verify; end if;
   end Report_Impact;

   function Run (Arguments : CLI.Argument_Vectors.Vector) return String is
      V : constant Request := Parse (Arguments);
      DB : Store;
      Status : Results.Operation_Result;
      Head : Graph;
      Next : Stored_Entity;
      Data : Text;
   begin
      Open (DB, S (V.Database), V.Action = "refresh", Status, Require_Existing => True);
      Check (Status.Kind = Results.Success and then Identity (DB) = V.Coordinator,
             "coordinator unavailable or changed");
      if V.Action = "refresh" then
         if V.Generation > 1 then
            Check (Read (DB, V.Generation - 1, S (V.Assessment)).Coordinator = V.Coordinator,
                   "previous generation belongs to another registry");
         end if;
         Head := Capture (DB, V.Generation, S (V.Registry), S (V.Assessment), V.Extra (1 .. V.Count));
      else
         Head := Read (DB, V.Generation, S (V.Assessment));
      end if;
      Storage.Read (DB, "portfolio-graph:" & Num (Head.Generation + 1), Next, Status);
      Check (Status.Kind in Results.Success | Results.Not_Found, "cannot inspect graph head");
      Data := U ("{""schema_version"":1,""kind"":""dependency-report"",""action"":" & Quote (V.Action)
                 & ",""generation"":" & Num (Head.Generation) & ",""coordinator"":" & Quote (Head.Coordinator)
                 & ",""assessment"":" & Quote (Head.Assessment) & ",""snapshot"":" & Quote (Head.Snapshot)
                 & ",""stored_head"":" & Flag (Status.Kind = Results.Not_Found)
                 & ",""integration_authorized"":false");
      if V.Action = "refresh" then
         Append (Data, ",""node_count"":" & Num (Head.Nodes.Last_Index));
      else
         declare
            View : constant A.Analysis := A.Analyze (Head);
         begin
            if S (V.Action) in "show" | "graph" then
               Render_Nodes (Head, View, V.Project, Data);
            else
               Check (Status.Kind = Results.Not_Found, "superseded graph generation");
               Report_Impact (DB, V, Head, View, Data);
            end if;
         end;
      end if;
      Close (DB, Status);
      Check (Status.Kind = Results.Success, "could not close coordinator");
      return S (Data) & "}";
   exception
      when Unavailable => raise;
      when others => raise Unavailable with "unsupported or unavailable dependency evidence";
   end Run;
end Quality_Manager.Storage.Portfolio.Reports;
