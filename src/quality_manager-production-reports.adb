with GNAT.SHA256;
with Quality_Manager.Production.Metrics;
with Quality_Manager.Release_Artifacts;
with Quality_Manager.Storage.Stages;

package body Quality_Manager.Production.Reports is
   use Ada.Strings.Unbounded;
   use Results;
   package G renames Storage.Stages;
   use type G.Step;

   procedure Render
     (Item : in out Storage.Store; Contract : Binding; Run, Ledger_Path, Public_Key_Path : String;
      Bytes : out Text; Result : out Operation_Result) is
      Counts : Metrics.Summary;
      Record_Image : G.Receipt;
      Rows : Text;
   begin
      Bytes := Null_Unbounded_String;
      Metrics.Evaluate (Item, Contract, Run, Ledger_Path, Public_Key_Path, Counts, Result);
      if Result.Kind /= Success then return; end if;
      for Phase in G.Step loop
         G.Resolve (Item, Contract, Run, Phase, Record_Image, Result);
         if Result.Kind /= Success then return; end if;
         if Phase /= G.Baseline then Append (Rows, ','); end if;
         Append (Rows, "{""stage"":""" & Phase'Image & """,""receipt"":""" & To_String (Record_Image.Digest)
                 & """,""evidence"":""" & To_String (Record_Image.Evidence_SHA256) & """}");
      end loop;
      if Record_Image.Digest /= Counts.Decision_Digest then
         Result := Make_Result (Stale_Evidence);
         return;
      end if;
      Bytes := To_Unbounded_String
        ("{""schema_version"":1,""kind"":""production-qualification-report-v1"",""run"":""" & Run
         & """,""contract_sha256"":""" & Fingerprint (Contract) & """,""contract"":" & Canonical (Contract)
         & ",""stages"":[" & To_String (Rows) & "],""projects"":" & Counts.Projects'Image
         & ",""remediations"":" & Counts.Remediations'Image & ",""days"":" & Counts.Days'Image
         & ",""scheduled_minutes"":" & Counts.Scheduled_Minutes'Image
         & ",""available_minutes"":" & Counts.Available_Minutes'Image
         & ",""thresholds_met"":true,""activation_authorized"":false}" & ASCII.LF);
   end Render;

   procedure Export_Report
     (Item : in out Storage.Store; Contract : Binding;
      Run, Ledger_Path, Public_Key_Path, Private_Key_Path, Report_Path : String;
      Result : out Results.Operation_Result) is
      Bytes : Text;
   begin
      Render (Item, Contract, Run, Ledger_Path, Public_Key_Path, Bytes, Result);
      if Result.Kind /= Success then return; end if;
      Release_Artifacts.Write_Signed
        (Report_Path, Private_Key_Path, To_String (Contract.Verifier), To_String (Bytes), Result);
      if Result.Kind = Success then
         Release_Artifacts.Verify_Exact
           (Report_Path, Public_Key_Path, To_String (Contract.Verifier),
            GNAT.SHA256.Digest (To_String (Bytes)), Result);
      end if;
   end Export_Report;

   procedure Verify_Report
     (Item : in out Storage.Store; Contract : Binding;
      Run, Ledger_Path, Public_Key_Path, Report_Path : String;
      Result : out Results.Operation_Result) is
      Bytes : Text;
   begin
      Render (Item, Contract, Run, Ledger_Path, Public_Key_Path, Bytes, Result);
      if Result.Kind /= Success then return; end if;
      Release_Artifacts.Verify_Exact
        (Report_Path, Public_Key_Path, To_String (Contract.Verifier), GNAT.SHA256.Digest (To_String (Bytes)), Result);
   end Verify_Report;
end Quality_Manager.Production.Reports;
