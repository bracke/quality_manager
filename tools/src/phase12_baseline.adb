with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Strings.Fixed;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;

package body Phase12_Baseline is
   use Ada.Strings.Unbounded;
   package D renames Jsonlib.Documents;
   use type D.Value_Kind;

   function Name (Producer : Producer_Id) return String is
     (case Producer is
         when Quality_Manager => "quality_manager",
         when Ada_Quality => "ada_quality",
         when Ada_Quality_Summary => "ada_quality_summary",
         when Improve => "improve",
         when Model_Runner => "model_runner");

   procedure Require (Condition : Boolean; Detail : String) is
   begin
      if not Condition then raise Constraint_Error with Detail; end if;
   end Require;

   function Read_Coverage
     (Text, Source_Fingerprint, Toolchain_Fingerprint : String) return Coverage_Counts
   is
      package Fields is new Ada.Containers.Indefinite_Ordered_Maps (String, String);
      Values : Fields.Map;
      First : Positive := Text'First;

      function Per_File_Field (Key : String) return Boolean is
         Last : constant Integer :=
           (if Key'Length > 8 and then Key (Key'Last - 7 .. Key'Last) = "_covered" then Key'Last - 8
            elsif Key'Length > 6 and then Key (Key'Last - 5 .. Key'Last) = "_total" then Key'Last - 6
            else Key'First - 1);
      begin
         return Key'Length > 5 and then Key (Key'First .. Key'First + 4) = "file_"
           and then Last >= Key'First + 5
           and then (for all C of Key (Key'First + 5 .. Last) => C in 'a' .. 'z' | '0' .. '9' | '_' | '-');
      end Per_File_Field;

      function Field (Key : String) return String is
      begin
         Require (Values.Contains (Key), "missing coverage field: " & Key);
         return Values (Key);
      end Field;

      function Count (Key : String) return Natural is
         Value : constant String := Field (Key);
      begin
         Require (Value'Length in 1 .. 10 and then (for all C of Value => C in '0' .. '9'),
                  "invalid coverage count: " & Key);
         return Natural'Value (Value);
      end Count;
   begin
      Require (Text'Length in 1 .. 4 * 1_024 * 1_024, "coverage summary exceeds its input bound");
      Require (Source_Fingerprint /= "" and then Toolchain_Fingerprint /= "",
               "coverage requires independently resolved source and toolchain identities");
      for Last in Text'First .. Text'Last + 1 loop
         if Last > Text'Last or else Text (Last) = ASCII.LF then
            if Last > First then
               declare
                  Line : constant String := Text (First .. Last - 1);
                  Cut : constant Natural := Ada.Strings.Fixed.Index (Line, "=");
               begin
                  Require (Cut > Line'First and then Cut < Line'Last, "invalid coverage field");
                  declare
                     Key : constant String := Line (Line'First .. Cut - 1);
                  begin
                     Require
                       (Key in "covered" | "total" | "complete" | "inventory"
                          | "source_fingerprint" | "toolchain_fingerprint" | "excluded_ada_quality_coverage"
                        or else Per_File_Field (Key), "unsupported coverage field: " & Key);
                     Require (not Values.Contains (Key), "duplicate coverage field: " & Key);
                     Values.Insert (Key, Line (Cut + 1 .. Line'Last));
                  end;
               end;
            end if;
            First := Last + 1;
         end if;
      end loop;
      Require (Field ("complete") = "true", "coverage inventory is incomplete");
      Require (Field ("inventory") = "gcov-production-lines-v3", "unsupported coverage inventory contract");
      Require (Field ("source_fingerprint") = Source_Fingerprint, "coverage belongs to another source");
      Require (Field ("toolchain_fingerprint") = Toolchain_Fingerprint, "coverage belongs to another toolchain");
      if Values.Contains ("excluded_ada_quality_coverage") then
         Require (Field ("excluded_ada_quality_coverage") = "coverage-driver", "unsupported coverage exclusion");
      end if;
      for Cursor in Values.Iterate loop
         if Per_File_Field (Fields.Key (Cursor)) then
            declare
               Key : constant String := Fields.Key (Cursor);
               Is_Covered : constant Boolean := Key (Key'Last - 7 .. Key'Last) = "_covered";
               Stem : constant String := Key (Key'First .. Key'Last - (if Is_Covered then 8 else 6));
            begin
               Require (Values.Contains (Stem & "_covered") and then Values.Contains (Stem & "_total"),
                        "coverage per-file counts are incomplete");
               Require (Count (Stem & "_covered") <= Count (Stem & "_total"),
                        "coverage per-file counts are inconsistent");
            end;
         end if;
      end loop;
      declare
         Covered : constant Natural := Count ("covered");
         Total : constant Natural := Count ("total");
      begin
         Require (Total > 0 and then Covered <= Total, "coverage counts are inconsistent");
         Require (Long_Long_Integer (Covered) * 10 >= Long_Long_Integer (Total) * 9,
                  "production line coverage is below 90 percent");
         return (Covered, Total);
      end;
   end Read_Coverage;

   function Parse (Text : String) return Bindings is
      Doc : D.Document;
      Error : Jsonlib.Errors.Error_Info;

      function Field (Parent : D.Node; Key : String) return String is
        (Doc.As_String (Doc.Member (Parent, Key)));

      function Is_Revision (Value : String) return Boolean is
        (Value'Length = 40 and then (for all C of Value => C in '0' .. '9' | 'a' .. 'f'));
   begin
      Jsonlib.Parsers.Parse
        (Text, Doc, Error, (Max_Depth => 6, Max_Length => 16 * 1_024,
                           Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error), "baseline proof is not bounded strict JSON");
      Require (Doc.Kind (Doc.Root) = D.Object_Value and then Doc.Length (Doc.Root) = 4,
               "baseline proof must contain exactly the four schema-1 fields");
      Require (Doc.As_Integer (Doc.Member (Doc.Root, "schema_version")) = 1,
               "unsupported baseline proof schema");
      Require (Field (Doc.Root, "kind") = "phase12-baseline-proof", "unsupported baseline proof contract");
      declare
         Producers : constant D.Node := Doc.Member (Doc.Root, "producers");
         Reference : constant D.Node := Doc.Member (Doc.Root, "model_runner_verification");
         Id : constant String := Field (Reference, "verification_id");
         Result : Bindings;
      begin
         Require (Doc.Kind (Producers) = D.Object_Value and then Doc.Length (Producers) = 5,
                  "baseline proof must bind exactly the five producer repositories");
         for Producer in Producer_Id loop
            declare
               Revision : constant String := Field (Producers, Name (Producer));
            begin
               Require (Is_Revision (Revision), "baseline requires an exact lowercase commit for " & Name (Producer));
               Result.Revisions (Producer) := To_Unbounded_String (Revision);
            end;
         end loop;
         Require (Doc.Kind (Reference) = D.Object_Value and then Doc.Length (Reference) = 6,
                  "baseline producer reference must contain exactly six schema-1 fields");
         Require (Doc.As_Integer (Doc.Member (Reference, "schema_version")) = 1
                  and then Field (Reference, "kind") = "phase12-producer-verification"
                  and then Field (Reference, "repository") = "model_runner"
                  and then Field (Reference, "profile") = "phase12_baseline",
                  "unsupported baseline producer reference contract");
         Require (Field (Reference, "commit") = To_String (Result.Revisions (Model_Runner)),
                  "baseline producer reference is bound to another revision");
         Require (Id'Length in 10 .. 32 and then Id (Id'First .. Id'First + 3) = "VER-"
                  and then (for all C of Id (Id'First + 4 .. Id'Last) => C in '0' .. '9'),
                  "baseline producer reference must name a native verification record");
         Result.Model_Runner_Reference := To_Unbounded_String
           (Jsonlib.Serializers.To_String (Doc, Reference, (Sort_Members => True, others => <>)));
         return Result;
      end;
   end Parse;
end Phase12_Baseline;
