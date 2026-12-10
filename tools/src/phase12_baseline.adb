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
