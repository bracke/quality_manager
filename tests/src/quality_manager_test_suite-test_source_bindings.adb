separate (Quality_Manager_Test_Suite)
procedure Test_Source_Bindings (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package B renames Quality_Manager.Source_Bindings;
   use Quality_Manager.Results;
   Original : constant B.Binding :=
     (To_Unbounded_String ("aq:0123456789abcdef"),
      To_Unbounded_String ("working-sha256-v4:abcdef"),
      To_Unbounded_String ("native-fedcba9876543210"),
      To_Unbounded_String ("PROJECT-native"), To_Unbounded_String ("policy-native"));
   Value : B.Binding;
   Result : Operation_Result;
   Payload : constant String := B.Encode (Original);
   Finding_Text : constant String := "finding:binding:" & String'[1 .. 80 => 'f'];
   procedure Refuse (Document : String; Expected : Result_Kind := Incompatible_Contract) is
   begin
      B.Decode (Document, Value, Result);
      Assert (Result.Kind = Expected, "source binding refused: " & Result.Kind'Image & " " & Document);
   end Refuse;
   procedure Native_Check
     (Assessment : String := To_String (Original.Assessment_Source);
      Source : String := To_String (Original.Native_Source);
      Project : String := To_String (Original.Native_Project);
      Policy : String := To_String (Original.Native_Policy);
      Expected : Result_Kind := Success) is
   begin
      B.Check_Native (Original, Assessment, Source, Project, Policy, Result);
      Assert (Result.Kind = Expected, "distinct owner identities: " & Result.Kind'Image);
   end Native_Check;
begin
   B.Decode (Payload, Value, Result);
   Assert (Result.Kind = Success and then B.Encode (Value) = Payload,
           "five distinct owner identities round trip without cross-domain comparison");
   Native_Check;
   Native_Check (Assessment => "wrong-aq", Expected => Integrity_Error);
   Native_Check (Source => "changed-native", Expected => Stale_Evidence);
   Native_Check (Source => To_String (Original.Assessment_Source), Expected => Stale_Evidence);
   Native_Check (Project => "changed-project", Expected => Integrity_Error);
   Native_Check (Policy => "changed-policy", Expected => Stale_Evidence);
   Native_Check (Source => "", Expected => Incompatible_Contract);
   Native_Check (Project => "", Expected => Incompatible_Contract);
   Native_Check (Policy => "", Expected => Incompatible_Contract);
   Refuse ("", Stale_Evidence);
   Refuse ("{", Integrity_Error);
   Refuse ("[]");
   Refuse ("{}");
   Refuse (Payload (Payload'First .. Payload'Last - 1) & ",""unknown"":""x""}");
   Refuse (Payload (Payload'First .. Payload'Last - 1) & ",""native_source"":""x""}", Integrity_Error);
   declare
      Changed : B.Binding := Original;
   begin
      Changed.Native_Source := Null_Unbounded_String;
      Refuse (B.Encode (Changed));
      Changed.Native_Source := To_Unbounded_String ([1 .. 257 => 'x']);
      Refuse (B.Encode (Changed));
      Changed.Native_Source := To_Unbounded_String ("bad" & ASCII.LF & "source");
      Refuse (B.Encode (Changed));
   end;
   declare
      Findings : Unbounded_String;
      procedure Refuse_Retained (Document : String) is
      begin
         B.Read_Retained (Document, Value, Findings, Result);
         Assert (Result.Kind /= Success and then Length (Findings) = 0,
                 "malformed retained owner and finding evidence refused");
      end Refuse_Retained;
      Retained : constant String := B.Retained (Original, Finding_Text);
   begin
      B.Read_Retained (Retained, Value, Findings, Result);
      Assert (Result.Kind = Success and then B.Encode (Value) = Payload and then
              To_String (Findings) = Finding_Text, "complete retained evidence round trip");
      Assert (B.Reference (Retained) /= B.Reference (B.Retained (Original, Finding_Text & "changed")),
              "immutable source binding address also binds exact finding identities");
      Refuse_Retained ("{");
      Refuse_Retained ("[]");
      Refuse_Retained ("{}");
      Refuse_Retained ("{""binding"":" & Payload & ",""findings"":1}");
      Refuse_Retained ("{""binding"":{},""findings"":""x""}");
      Refuse_Retained (Retained (Retained'First .. Retained'Last - 1) & ",""unknown"":""x""}");
      Refuse_Retained (Retained (Retained'First .. Retained'Last - 1) & ",""findings"":""x""}");
      Refuse_Retained ("{""binding"":" & Payload & ",""findings"":""" & String'[1 .. 16_384 => 'x'] & """}");
   end;
   declare
      Path : constant String := "/tmp/quality-manager-owner-binding.database";
      Store : Quality_Manager.Storage.Store;
      Work, Loaded : Quality_Manager.Storage.Schema.Work_Item;
      Rows : Quality_Manager.Storage.Entity_Vectors.Vector;
   begin
      if Ada.Directories.Exists (Path) then Ada.Directories.Delete_File (Path); end if;
      Quality_Manager.Storage.Open (Store, Path, True, Result);
      Assert (Result.Kind = Success, "source binding store opened");
      Work :=
        (Work_Id => To_Unbounded_String ("work:binding"),
         Global_Remediation => To_Unbounded_String ("rem:binding"),
         Project => (To_Unbounded_String ("aq-database"), 7, To_Unbounded_String ("/bound-project")),
         Origin => Quality_Manager.Model.Maintenance,
         Finding_Identities => To_Unbounded_String (Finding_Text),
         Baseline_Assessment_Run => 6, Improve_Plan_Id => To_Unbounded_String ("PLAN-001"),
         Improve_Revision => 1, Improve_Task_Id => To_Unbounded_String ("IMP-001"),
         Improve_Content_SHA256 => To_Unbounded_String ("plan-content-sha256-v2:" & String'[1 .. 64 => 'a']),
         Planned_Source_Fingerprint => Original.Assessment_Source,
         Owner_Source_Binding => To_Unbounded_String (Payload),
         Effective_Policy_Digest => To_Unbounded_String ("aq-policy"),
         State => Quality_Manager.Model.Published, others => <>);
      Quality_Manager.Storage.Records.Save (Store, Work, Result);
      Assert (Result.Kind = Success, "distinct binding persisted");
      Quality_Manager.Storage.Close (Store, Result);
      Quality_Manager.Storage.Open (Store, Path, True, Result);
      Quality_Manager.Storage.Decoding.Read_Work (Store, "work:binding", Loaded, Result);
      Assert (Result.Kind = Success and then Loaded.Owner_Source_Binding = Work.Owner_Source_Binding and then
              Loaded.Planned_Source_Fingerprint = Work.Planned_Source_Fingerprint and then
              Loaded.Finding_Identities = Work.Finding_Identities,
              "binding, long finding identities, and AQ identity survive independent reopen");
      Work.Work_Id := To_Unbounded_String ("work:mismatched-binding");
      Work.Planned_Source_Fingerprint := To_Unbounded_String ("wrong-assessment");
      Quality_Manager.Storage.Records.Save (Store, Work, Result);
      Assert (Result.Kind = Integrity_Error, "mismatched binding refused before persistence");
      Quality_Manager.Storage.List (Store, Quality_Manager.Storage.Work_Item_Record, Rows, 10, Result);
      Assert (Result.Kind = Success and then Natural (Rows.Length) = 1,
              "invalid binding did not append work or rewrite retained work");
      declare
         Before, After : Quality_Manager.Storage.Entity_Vectors.Vector;
         Bound : B.Binding := Original;
         Missing : Unbounded_String;
      begin
         Quality_Manager.Storage.List (Store, Quality_Manager.Storage.Metadata_Record, Before, 100, Result);
         Assert (Result.Kind = Success, "binding metadata count before atomic refusal");
         Bound.Native_Source := To_Unbounded_String ("a-new-native-binding-that-must-roll-back");
         Work.Work_Id := To_Unbounded_String ("work:oversized-binding");
         Work.Planned_Source_Fingerprint := Bound.Assessment_Source;
         Work.Owner_Source_Binding := To_Unbounded_String (B.Encode (Bound));
         Work.Effective_Policy_Digest := To_Unbounded_String (String'[1 .. 2_000 => 'x']);
         Quality_Manager.Storage.Records.Save (Store, Work, Result);
         Assert (Result.Kind /= Success, "oversized work refuses after binding preparation");
         Quality_Manager.Storage.List (Store, Quality_Manager.Storage.Metadata_Record, After, 100, Result);
         Assert (Result.Kind = Success and then Natural (Before.Length) = Natural (After.Length),
                 "work refusal rolls back every source binding chunk and descriptor");
         Quality_Manager.Storage.Read_Source_Binding
           (Store, B.Reference (B.Retained (Bound, To_String (Work.Finding_Identities))), Missing, Result);
         Assert (Result.Kind = Not_Found and then Length (Missing) = 0, "refused binding leaves no orphan");
         Quality_Manager.Storage.Read_Source_Binding (Store, "bad", Missing, Result);
         Assert (Result.Kind = Integrity_Error, "malformed binding address refused");
         Work.Work_Id := To_Unbounded_String ("work:binding");
         Work.Effective_Policy_Digest := To_Unbounded_String ("aq-policy");
         Work.Finding_Identities := To_Unbounded_String (Finding_Text);
         Work.Planned_Source_Fingerprint := Original.Assessment_Source;
         Work.Owner_Source_Binding := To_Unbounded_String (Payload);
         Quality_Manager.Storage.Records.Save (Store, Work, Result);
         Assert (Result.Kind = Success, "exact bound-work replay remains immutable and idempotent");
      end;
      Quality_Manager.Storage.Close (Store, Result);
      Ada.Directories.Delete_File (Path);
   end;
end Test_Source_Bindings;
