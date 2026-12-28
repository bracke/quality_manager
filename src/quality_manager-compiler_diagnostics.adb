with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.Regpat;
with Quality_Manager.Identities;

package body Quality_Manager.Compiler_Diagnostics is
   package RX renames GNAT.Regpat;
   function T (Value : Unbounded_String) return String renames To_String;
   function B (Value : String) return Unbounded_String renames To_Unbounded_String;
   Max_Size : constant := 800;

   function Explain (Message : String) return String is
      M : RX.Match_Array (0 .. 2);
      function Capture (Index : Positive) return String is
        (Message (M (Index).First .. M (Index).Last));
   begin
      if Message'Length > 512 then return ""; end if;
      RX.Match ("^""([A-Za-z][A-Za-z0-9_]*)"" is undefined", Message, M);
      if M (0).First /= 0 then return "undefined " & Capture (1) & ". Declare before use"; end if;
      RX.Match ("^missing case values: ""([A-Za-z][A-Za-z0-9_]*)"" \.\. ""([A-Za-z][A-Za-z0-9_]*)""", Message, M);
      if M (0).First /= 0 then return "missing case values " & Capture (1) & " .. " & Capture (2); end if;
      if Ada.Strings.Fixed.Index (Message, "missing case value") = Message'First then
         return "missing case alternatives";
      elsif Ada.Strings.Fixed.Index (Message, "expected type") = Message'First then
         return "type mismatch";
      elsif Ada.Strings.Fixed.Index (Message, "missing ") = Message'First then
         return "missing syntax or declaration";
      elsif Ada.Strings.Fixed.Index (Message, "statement expected") = Message'First then
         return "statement expected";
      elsif Ada.Strings.Fixed.Index (Message, "binary operator expected") = Message'First then
         return "binary operator expected";
      end if;
      --  Do not convert missing dependencies or runner failures into code rejections.
      return "";
   end Explain;

   function Inspect
     (Subject : Candidates.Evidence; Unit_Name : String; Reference_OK, Candidate_Completed : Boolean;
      Exit_Code : Integer; Output : String) return Report is
      Result : Report;
      First : Positive := Output'First;
      procedure Parse (Line : String) is
         Match : RX.Match_Array (0 .. 3);
      begin
         if Line'Length <= Unit_Name'Length or else Line'Length > 768
           or else Line (Line'First .. Line'First + Unit_Name'Length - 1) /= Unit_Name
         then return; end if;
         RX.Match ("^:([0-9]+):([0-9]+): (error|warning): ",
                   Line (Line'First + Unit_Name'Length .. Line'Last), Match);
         if Match (0).First = 0 then return; end if;
         declare
            Message : constant String := Line (Match (0).Last + 1 .. Line'Last);
            Why : constant String :=
              (if Line (Match (3).First .. Match (3).Last) = "error" then Explain (Message)
               elsif Message = "array aggregate using () is an obsolescent syntax, use [] instead [-gnatwj]" then
                 "use [] for array aggregates"
               elsif Message in "Constraint_Error will be raised at run time [enabled by default]"
                 | "Constraint_Error will be raised at run time" then "Constraint_Error will be raised at run time"
               elsif Ada.Strings.Fixed.Index (Message, "wrong length for array of type ") = Message'First then
                 "wrong array length. Check fixed string widths"
               else "");
            Part : constant String := Line (Line'First .. Match (2).Last) & " " & Why & ". ";
         begin
            if Why /= "" and then Length (Result.Text) + Part'Length <= Max_Size
              and then Index (Result.Text, Part) = 0
            then Append (Result.Text, Part); end if;
         end;
      end Parse;
   begin
      if not Reference_OK or else not Candidate_Completed or else Exit_Code not in 1 | 4
        or else Unit_Name'Length not in 5 .. 120
        or else (for some Ch of Unit_Name => Ch not in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.')
        or else Unit_Name (Unit_Name'Last - 3 .. Unit_Name'Last) not in ".adb" | ".ads"
      then return Result; end if;
      for K in Output'Range loop
         if Output (K) = ASCII.LF then
            Parse (Output (First .. K - 1));
            First := K + 1;
         end if;
      end loop;
      Parse (Output (First .. Output'Last));
      if Length (Result.Text) > 0 then
         Result.Binding := B (Candidates.Qualification_Binding (Subject));
      end if;
      return Result;
   end Inspect;

   function Detail (Item : Report) return String is (T (Item.Text));

   function Digest (Subject : Candidates.Evidence; Text : String) return String is
     (Identities.Canonical_Digest
        ([Identities.Text_Value ("compiler-rejection-v1"),
          Identities.Text_Value (Candidates.Qualification_Binding (Subject)), Identities.Text_Value (Text)]));

   function Receipt (Item : Report; Subject : Candidates.Evidence) return String is
     (if Length (Item.Text) = 0 or else Item.Binding /= Candidates.Qualification_Binding (Subject)
      then "" else Digest (Subject, Detail (Item)) & ":" & Detail (Item));

   function Read (Data : String; Subject : Candidates.Evidence) return String is
   begin
      if Data'Length not in 66 .. 65 + Max_Size or else Data (Data'First + 64) /= ':' then return ""; end if;
      declare
         Text : constant String := Data (Data'First + 65 .. Data'Last);
      begin
         return (if Data (Data'First .. Data'First + 63) = Digest (Subject, Text) then Text else "");
      end;
   end Read;
end Quality_Manager.Compiler_Diagnostics;
