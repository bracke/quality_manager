with Ada.Strings.Fixed;

separate (Quality_Manager.Storage.Portfolio.Algorithms)
package body Invalidation is
   package Q renames Quality_Manager.Qualification;
   use type Interfaces.Unsigned_64;
   use type Results.Result_Kind;
   use type Q.Producer_Kind;
   use type Q.Gate_State;

   function Observe
     (Item : in out Store; First, Latest : Positive; Assessment, Consumer : String;
      Evidence : Q.Witness) return Receipt is
      Lock : Capture_Lock;
      pragma Unreferenced (Lock);
      Result : Receipt;
      Row : Stored_Entity;
      Status : Results.Operation_Result;
   begin
      Check (Latest >= First and then Latest - First < 64 and then Latest < Positive'Last
             and then Evidence.Version = 1 and then Evidence.Producer = Q.Dependency_Qualifier
             and then Evidence.State = Q.Satisfied and then Length (Evidence.Evidence_Id) > 0
             and then Hex (S (Evidence.Evidence_Digest)) and then Hex (S (Evidence.Subject_Digest))
             and then Hex (S (Evidence.Policy_Digest)) and then Evidence.Valid_Until > Evidence.Observed_At);
      Result := (First, To_Unbounded_String (Identity (Item)), To_Unbounded_String (Assessment),
                 To_Unbounded_String (Consumer), Null_Unbounded_String,
                 To_Unbounded_String (Q.Witness_Digest (Q.Impact, Evidence)));
      for Generation in First .. Latest loop
         declare
            Snapshot : constant Graph := Read (Item, Generation, Assessment);
            View : constant Analysis := Analyze (Snapshot);
            Digest : constant String := Fingerprint (View, Consumer);
         begin
            Check (for some Node of Snapshot.Nodes => Key (Node) = Consumer);
            if Generation = First then
               Result.Closure := To_Unbounded_String (Digest);
            else
               Check (Result.Closure = Digest);
            end if;
            if Generation = Latest then
               declare
                  Reachable : constant Keys.Set := Lookup (View, Consumer, True, False);
               begin
                  for Node of Snapshot.Nodes loop
                     if Key (Node) = Consumer or else Reachable.Contains (Key (Node)) then
                        Check (AQ.Current (Node.Source));
                     end if;
                  end loop;
               end;
            end if;
         end;
      end loop;
      Storage.Read (Item, "portfolio-graph:" & Ada.Strings.Fixed.Trim (Positive'Image (Latest + 1), Ada.Strings.Both),
                    Row, Status);
      Check (Status.Kind = Results.Not_Found);
      return Result;
   exception
      when AQ.Unavailable => raise Unavailable;
   end Observe;

   function Bind
     (Item : in out Store; Generation : Positive; Assessment, Consumer : String;
      Evidence : Q.Witness) return Receipt is
     (Observe (Item, Generation, Generation, Assessment, Consumer, Evidence));

   procedure Revalidate
     (Item : in out Store; Latest : Positive; Assessment, Consumer : String;
      Original : Receipt; Evidence : in out Q.Witness) is
   begin
      if Evidence.State = Q.Satisfied and then
        (Original.First = 0 or else Original /= Observe (Item, Original.First, Latest, Assessment, Consumer, Evidence))
      then
         Evidence.State := Q.Unresolved;
      end if;
   exception
      when Unavailable => Evidence.State := Q.Unresolved;
      when others =>
         Evidence.State := Q.Unresolved;
         raise;
   end Revalidate;
end Invalidation;
