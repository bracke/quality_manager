with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Strings.Fixed;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Storage.Stages;

package body Quality_Manager.Production.Metrics is
   use Ada.Strings.Unbounded;
   use Results;
   package Keys is new Ada.Containers.Indefinite_Ordered_Sets (String);
   package G renames Storage.Stages;

   procedure Evaluate
     (Item : in out Storage.Store; Contract : Binding; Run, Ledger_Path, Public_Key_Path : String;
      Value : out Summary; Result : out Operation_Result) is
      Terminal : G.Receipt;
      Projects, Work, Executions, Evidence : Keys.Set;
      Counts : Summary;
      Exercises : Natural := 0;
      Last_Day : Natural := 0;
      Safe : Boolean := False;
      Invalid : exception;

      procedure Require (Condition : Boolean) is
      begin
         if not Condition then raise Invalid; end if;
      end Require;

      procedure Unique (Set : in out Keys.Set; Key : String) is
      begin
         Require (Hex (Key) and then not Set.Contains (Key));
         Set.Insert (Key);
      end Unique;

      procedure Observe (Input : String) is
         Line : constant String (1 .. Input'Length) := Input;
         Scheduled : Natural := 0;
      begin
         Require (Line'Length > 0);
         case Line (1) is
            when 'P' =>
               Require (Line'Length = 129);
               Unique (Projects, Line (2 .. 65));
               Unique (Evidence, Line (66 .. 129));
               Counts.Projects := Counts.Projects + 1;
            when 'R' =>
               Require (Line'Length = 257 and then Projects.Contains (Line (2 .. 65)));
               Unique (Work, Line (66 .. 129));
               Unique (Executions, Line (130 .. 193));
               Unique (Evidence, Line (194 .. 257));
               Counts.Remediations := Counts.Remediations + 1;
            when 'D' =>
               Require (Line'Length = 1_510 and then (for all C of Line (2 .. 6) => C in '0' .. '9'));
               Require (Natural'Value (Line (2 .. 6)) > Last_Day);
               Last_Day := Natural'Value (Line (2 .. 6));
               Unique (Evidence, Line (7 .. 70));
               for C of Line (71 .. 1_510) loop
                  case C is
                     when '-' => null;
                     when '0' => Scheduled := Scheduled + 1;
                     when '1' =>
                        Scheduled := Scheduled + 1;
                        Counts.Available_Minutes := Counts.Available_Minutes + 1;
                     when others => raise Invalid;
                  end case;
               end loop;
               Require (Scheduled > 0);
               Counts.Scheduled_Minutes := Counts.Scheduled_Minutes + Scheduled;
               Counts.Days := Counts.Days + 1;
            when 'X' =>
               Require (Line'Length = 67 and then (for all C of Line (2 .. 3) => C in '0' .. '9')
                        and then Natural'Value (Line (2 .. 3)) = Exercises + 1 and then Exercises < 12);
               Unique (Evidence, Line (4 .. 67));
               Exercises := Exercises + 1;
            when 'S' =>
               Require (not Safe and then Line'Length = 70 and then Line (2 .. 6) = "00000");
               Unique (Evidence, Line (7 .. 70));
               Safe := True;
            when others => raise Invalid;
         end case;
      end Observe;
   begin
      Value := (others => <>);
      G.Resolve (Item, Contract, Run, G.Decision, Terminal, Result);
      if Result.Kind /= Success then return; end if;
      Release_Artifacts.Verify_Exact
        (Ledger_Path, Public_Key_Path, To_String (Contract.Verifier), To_String (Terminal.Evidence_SHA256), Result);
      if Result.Kind /= Success then return; end if;
      declare
         Bytes : constant String := To_String (Terminal.Evidence);
         Header : constant String := "production-observations-v1:" & Fingerprint (Contract) & ":" & Run
           & ":" & To_String (Terminal.Previous) & ASCII.LF;
         First : Positive := Header'Length + 1;
         Last : Natural;
      begin
         Require (Bytes'Length > Header'Length and then Bytes (1 .. Header'Length) = Header);
         while First <= Bytes'Last loop
            Last := Ada.Strings.Fixed.Index (Bytes, "" & ASCII.LF, First);
            Require (Last > First);
            Observe (Bytes (First .. Last - 1));
            First := Last + 1;
         end loop;
      end;
      Require (Safe and then Exercises = 12);
      Counts.Decision_Digest := Terminal.Digest;
      Value := Counts;
      if Counts.Projects < Minimum_Projects or else Counts.Remediations < Minimum_Remediations
        or else Counts.Days < Minimum_Days
        or else Counts.Available_Minutes * 100 < Counts.Scheduled_Minutes * Availability_Percent
      then
         Result := Make_Result (Negative_Result, "production thresholds unmet");
      else
         Result := Make_Result (Success);
      end if;
   exception
      when Invalid =>
         Result := Make_Result (Integrity_Error, "invalid, repeated or unsafe production observation");
   end Evaluate;
end Quality_Manager.Production.Metrics;
