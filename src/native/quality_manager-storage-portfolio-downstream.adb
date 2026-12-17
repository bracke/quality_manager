with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Strings.Fixed;
with Ada_Quality.Assessment_Operations;
with GNAT.SHA256;
with Quality_Manager.Frames;
with Quality_Manager.Storage.Portfolio.Overlays;

package body Quality_Manager.Storage.Portfolio.Downstream is
   package A renames Algorithms;
   package Q renames Qualification;
   package Native renames Ada_Quality.Candidate_Sources;
   use type Interfaces.Unsigned_64;
   use type Q.Gate_State;
   use type Results.Result_Kind;
   use type AQ.Scope;
   use type Ada.Containers.Count_Type;
   function S (V : Text) return String renames To_String;
   function U (V : String) return Text renames To_Unbounded_String;

   function Hex (V : Text) return Boolean is
     (Length (V) = 64 and then (for all Ch of String'(S (V)) => Ch in 'a' .. 'f' | '0' .. '9'));

   procedure Require (Condition : Boolean) is
   begin
      if not Condition then raise Unavailable; end if;
   end Require;

   function Find (Value : Graph; Project : Identities.Project_Key) return Vertex is
   begin
      for Node of Value.Nodes loop
         if Node.Source.Context = AQ.Production and then Identities.Equal (Node.Project, Project) then
            return Node;
         end if;
      end loop;
      raise Unavailable with "producer absent from graph";
   end Find;

   function Mandatory (Snapshot : Graph; Producer : Identities.Project_Key) return A.Keys.Set is
     (A.Lookup (A.Analyze (Snapshot), A.Key (Find (Snapshot, Producer)), True, True));

   procedure Qualify
     (Item : in out Store; Generation : Positive; Database_Path : String;
      Producer : Identities.Project_Key; Subject : Native.View;
      Held : Scheduling.Reservation;
      Check : not null access procedure (Consumer : Vertex; Root, Binding : String; Value : out Observation);
      Packet : in out Q.Request; Result : out Results.Operation_Result) is
      Candidate : Candidates.Evidence renames Packet.Candidate;
      Registry : constant String := S (Producer.Quality_Database_Id);
      Head : Graph;
      View : A.Analysis;
      Source : Vertex;
      Required, Seen : A.Keys.Set;
      Report, Header : Text;
      Witness : Q.Witness;
      Status : Results.Operation_Result;
      function Digest (Bytes : Text) return String is (GNAT.SHA256.Digest (S (Bytes)));

      procedure Check_Current is
         Row : Stored_Entity;
         Extra : Contexts (1 .. Head.Nodes.Last_Index);
         Count : Natural := 0;
      begin
         Require (Native.Is_Current (Subject) and then Generation < Positive'Last);
         Storage.Read (Item, "portfolio-graph:" & Ada.Strings.Fixed.Trim (Positive'Image (Generation + 1),
                       Ada.Strings.Both), Row, Status);
         Require (Status.Kind = Results.Not_Found);
         for Node of Head.Nodes loop
            if Node.Source.Context /= AQ.Production then
               Count := Count + 1;
               Extra (Count) := (Node.Project.Quality_Project_Id, Node.Source.Root, Node.Source.Context);
            end if;
         end loop;
         Require (Capture (Item, Generation, Database_Path, Registry, Extra (1 .. Count)) = Head);
      end Check_Current;

      procedure Observe (Consumer : Vertex) is
         Stage : Overlays.Workspace;
         Id : constant String := A.Key (Consumer);
         Challenge : Text := Header;
         Answer : Observation;
      begin
         Frames.Put (Challenge, Id);
         Frames.Put (Challenge, A.Fingerprint (View, Id));
         Overlays.Prepare (Stage, Consumer.Source, S (Source.Source.Crate), S (Source.Source.Source_Identity),
                           S (Candidate.Candidate_Id), Subject);
         Check (Consumer, Overlays.Path (Stage), Digest (Challenge), Answer);
         Overlays.Verify (Stage);
         Overlays.Cleanup (Stage);
         Require (Answer.Version = 1 and then Answer.State = Q.Satisfied and then Answer.Binding = Digest (Challenge)
                  and then Length (Answer.Evidence_Id) in 1 .. 512 and then Hex (Answer.SHA256)
                  and then (for all Ch of String'(S (Answer.Evidence_Id)) => Ch in '!' .. '~')
                  and then not Seen.Contains (S (Answer.Evidence_Id))
                  and then Answer.Observed_At > 0 and then Answer.Observed_At <= Packet.Checked_At
                  and then Answer.Valid_Until > Packet.Checked_At);
         Seen.Insert (S (Answer.Evidence_Id));
         Witness.Valid_Until := Interfaces.Unsigned_64'Min (Witness.Valid_Until, Answer.Valid_Until);
         Frames.Put (Report, Id);
         Frames.Put (Report, A.Fingerprint (View, Id));
         Frames.Put (Report, S (Answer.Binding));
         Frames.Put (Report, S (Answer.Evidence_Id));
         Frames.Put (Report, S (Answer.SHA256));
         Frames.Put (Report, Answer.Observed_At'Image);
         Frames.Put (Report, Answer.Valid_Until'Image);
      end Observe;
   begin
      Packet.Gates (Q.Impact) := (others => <>);
      Result := Candidates.Validate (Candidate, Model.Candidate_Verifying);
      if Result.Kind /= Results.Success then return; end if;
      Require (Packet.Version = 1 and then Candidate.Target_Satisfied and then Hex (Packet.Policy_Digest)
               and then Packet.Checked_At > 0 and then Packet.Valid_Until > Packet.Checked_At
               and then Native.Registered_Path (Subject) = Producer.Canonical_Path
               and then Native.Identity (Subject) = Candidate.Candidate_Id
               and then Native.Fingerprint (Subject) = Candidate.Candidate_Source
               and then Ada_Quality.Assessment_Operations.Image (Native.Manifest (Subject))
                 = Candidate.Manifest_Digest);
      Head := Read (Item, Generation, Registry);
      View := A.Analyze (Head);
      Source := Find (Head, Producer);
      Required := A.Lookup (View, A.Key (Source), True, True);
      Check_Current;
      Witness := (1, Q.Dependency_Qualifier, Q.Satisfied, U (Candidates.Qualification_Binding (Candidate)),
                  Packet.Policy_Digest, Null_Unbounded_String, Null_Unbounded_String,
                  Packet.Checked_At, Packet.Valid_Until);
      Frames.Put (Header, "portfolio-impact-v2");
      Frames.Put (Header, Scheduling.Binding (Item, Held, Generation, Producer, Packet));
      Frames.Put (Header, S (Head.Coordinator));
      Frames.Put (Header, Registry);
      Frames.Put (Header, Generation'Image);
      Frames.Put (Header, S (Head.Snapshot));
      Frames.Put (Header, A.Key (Source));
      Frames.Put (Header, A.Fingerprint (View, A.Key (Source)));
      Frames.Put (Header, S (Witness.Subject_Digest));
      Frames.Put (Header, S (Witness.Policy_Digest));
      Frames.Put (Header, Required.Length'Image);
      Report := Header;
      for Id of Required loop
         for Node of Head.Nodes loop
            if A.Key (Node) = Id then
               Observe (Node);
               exit;
            end if;
         end loop;
      end loop;
      Require (Seen.Length = Required.Length);
      Check_Current;
      Witness.Evidence_Digest := U (Digest (Report));
      Witness.Evidence_Id := "portfolio-impact:" & Witness.Evidence_Digest;
      Save_Impact (Item, Producer, Witness, Generation, S (Report), Result);
      if Result.Kind = Results.Success then Packet.Gates (Q.Impact) := Witness; end if;
   exception
      when others =>
         Packet.Gates (Q.Impact) := (others => <>);
         Result := Results.Make_Result (Results.Not_Ready, "unresolved mandatory consumer", "qm.impact.unresolved");
   end Qualify;
end Quality_Manager.Storage.Portfolio.Downstream;
