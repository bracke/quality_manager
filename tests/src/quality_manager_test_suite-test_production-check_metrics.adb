with Quality_Manager.Health;
with Ada.Calendar.Conversions;
with Quality_Manager.Release_Policy;
with Quality_Manager.Production.Reports;
with Quality_Manager.Production.Metrics;
with Quality_Manager.Release_Artifacts;

separate (Quality_Manager_Test_Suite.Test_Production)
procedure Check_Metrics is
   package S renames Quality_Manager.Storage;
   package G renames S.Stages;
   package Reports renames P.Reports;
   package M renames P.Metrics;
   package A renames Quality_Manager.Release_Artifacts;
   Root : constant String := "/tmp/qualification-metrics";
   Secret : constant String := Root & "/test.key";
   Public : constant String := Root & "/test.pub";
   Path : constant String := Root & "/observations";
   Report : constant String := Root & "/report.json";
   DB : S.Store;
   Contract : P.Binding := Value;
   Result : R.Operation_Result;
   File : Ada.Text_IO.File_Type;
   Key : P.Text;
   type Scenario is (Exact, Below, Replay, Unsafe, Missing, Fixture_Data, Manual, Changed_Key, Changed_File);
   function H (Name : String) return String is (GNAT.SHA256.Digest (Name));
   function N (Number : Positive) return String is (Ada.Strings.Fixed.Trim (Number'Image, Ada.Strings.Both));

   procedure Check (Case_Id : Scenario; Expected : R.Result_Kind) is
      Run : constant String := H (Case_Id'Image);
      Binding : P.Binding := Contract;
      Previous, Ledger : P.Text;
      Saved : G.Receipt;
      Counts : M.Summary;
      procedure Row (Bytes : String) is
      begin
         Append (Ledger, Bytes & ASCII.LF);
      end Row;
      procedure Save (Phase : G.Step; Bytes : String) is
      begin
         G.Append (DB, Binding, Run, Phase, To_String (Previous), Bytes, H (Bytes), Saved, Result);
         Assert (Result.Kind = R.Success, "observation stage " & Phase'Image & " " & R.Message (Result));
         Previous := Saved.Digest;
      end Save;
   begin
      if Case_Id = Changed_Key then Binding.Verifier := Id ("other"); end if;
      Previous := To_Unbounded_String (P.Fingerprint (Binding));
      for Phase in G.Baseline .. G.Corrections loop Save (Phase, Phase'Image); end loop;
      Row ((if Case_Id = Fixture_Data then "fixture" else "production") & "-observations-v1:"
           & P.Fingerprint (Binding) & ":" & Run & ":" & To_String (Previous));
      for I in 1 .. 5 loop Row ("P" & H ("project" & N (I)) & H ("baseline" & N (I))); end loop;
      for I in 1 .. 30 loop
         Row ("R" & H ("project" & N (1 + I mod 5)) & H ("work" & N (I))
              & H ("execution" & N (if Case_Id = Replay and I = 30 then 1 else I)) & H ("verified" & N (I)));
      end loop;
      for I in 1 .. 7 loop
         Row ("D20" & N (100 + I) & H ("day" & N (I)) & String'(1 .. 18 => '1')
              & (if Case_Id = Below and I = 1 then "00" else "10") & String'(1 .. 1_420 => '-'));
      end loop;
      for I in 1 .. 12 loop
         if I /= 12 or Case_Id /= Missing then
            Row ("X" & (if I < 10 then "0" else "") & N (I) & H ("exercise" & N (I)));
         end if;
      end loop;
      Row ((if Case_Id = Unsafe then "S00001" else "S00000") & H ("safety"));
      if Case_Id = Manual then Row ("totals=5,30,7,95"); end if;
      Save (G.Decision, To_String (Ledger));
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Path);
      Ada.Text_IO.Put_Line (File, Slice (Ledger, 1, Length (Ledger) - 1));
      if Case_Id = Changed_File then Ada.Text_IO.Put_Line (File, "extra"); end if;
      Ada.Text_IO.Close (File);
      A.Sign (Path, Secret, Result);
      Assert (Result.Kind = R.Success, "fixture signature " & R.Message (Result));
      M.Evaluate (DB, Binding, Run, Path, Public, Counts, Result);
      Assert (Result.Kind = Expected, Case_Id'Image & " " & Result.Kind'Image & " " & R.Message (Result));
      if Case_Id = Exact then
         Assert (Counts.Projects = 5 and then Counts.Remediations = 30 and then Counts.Days = 7
                 and then Counts.Scheduled_Minutes = 140 and then Counts.Available_Minutes = 133
                 and then Counts.Decision_Digest = Saved.Digest, "derive signed threshold boundary");
         A.Generate_Keypair (Secret & ".alt", Public & ".alt", Result);
         Assert (Result.Kind = R.Success, "alternate signer");
         Reports.Export_Report (DB, Binding, Run, Path, Public, Secret & ".alt", Report, Result);
         Assert (Result.Kind = R.Integrity_Error and then not Ada.Directories.Exists (Report), "wrong signing key");
         Reports.Export_Report (DB, Binding, Run, Path, Public, Secret, Report, Result);
         Assert (Result.Kind = R.Success, "signed export " & R.Message (Result));
         Reports.Verify_Report (DB, Binding, Run, Path, Public, Report, Result);
         Assert (Result.Kind = R.Success, "independent signed report verification");
         Reports.Export_Report (DB, Binding, Run, Path, Public, Secret, Report, Result);
         Assert (Result.Kind = R.Invalid_Request, "no report overwrite");
         Ada.Directories.Delete_File (Report & ".sig");
         Reports.Verify_Report (DB, Binding, Run, Path, Public, Report, Result);
         Assert (Result.Kind /= R.Success, "missing detached signature");
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Report);
         Ada.Text_IO.Put_Line (File, "{}");
         Ada.Text_IO.Close (File);
         A.Sign (Report, Secret, Result);
         Assert (Result.Kind = R.Success, "valid signature over substituted report");
         Reports.Verify_Report (DB, Binding, Run, Path, Public, Report, Result);
         Assert (Result.Kind = R.Integrity_Error, "reject a signed substitute");
      elsif Case_Id = Below then
         Reports.Export_Report (DB, Binding, Run, Path, Public, Secret, Report & ".below", Result);
         Assert (Result.Kind = R.Negative_Result and then not Ada.Directories.Exists (Report & ".below"),
                 "no passing report below threshold");
      end if;
      Ada.Directories.Delete_File (Path & ".sig");
   end Check;
begin
   if Ada.Directories.Exists (Root) then Ada.Directories.Delete_Tree (Root); end if;
   Ada.Directories.Create_Directory (Root);
   A.Generate_Keypair (Secret, Public, Result);
   Assert (Result.Kind = R.Success, "generate ephemeral verifier");
   Ada.Text_IO.Open (File, Ada.Text_IO.In_File, Public);
   while not Ada.Text_IO.End_Of_File (File) loop Append (Key, Ada.Text_IO.Get_Line (File) & ASCII.LF); end loop;
   Ada.Text_IO.Close (File);
   Contract.Verifier := Id (To_String (Key));
   declare
      package Supervised renames Quality_Manager.Maintenance.Supervised;
      Config : constant String := "fixtures/phase12-production-config.json";
      Approval : constant String := Root & "/approval";
      Grant : Supervised.Request;
      Collected : Boolean := False;
      procedure Refuse
        (Reading : out Quality_Manager.Health.Snapshot; Cost : out S.Capacity_Request; Status : out R.Operation_Result)
      is
      begin
         Collected := True;
         Reading := (others => <>);
         Cost := (others => <>);
         Status := R.Make_Result (R.Not_Ready);
      end Refuse;
      procedure Attempt (Expected : R.Result_Kind) is
      begin
         Supervised.Run
           (Grant, Config, "", Approval, Public, To_String (Contract.Verifier),
            Quality_Manager.Policies.Initial_Maximum, (others => <>), (others => <>), DB, Result);
         Assert (Result.Kind = Expected and then not S.Is_Open (DB), "signed request " & Result.Kind'Image);
         Supervised.Run
           (Grant, Config, "", Approval, Public, To_String (Contract.Verifier),
            Quality_Manager.Policies.Initial_Maximum, (others => <>), (others => <>), DB, Result, Refuse'Access);
         Assert (not Collected and then Result.Kind = Expected and then not S.Is_Open (DB),
                 "untrusted grants cannot trigger late observation");
      end Attempt;
   begin
      Grant.Project := (Id ("db"), 1, To_Unbounded_String ("/project"));
      Grant.Coordinator := Id ("store");
      Grant.Deployment_Id := To_Unbounded_String ("local-observe");
      Grant.Config_SHA256 := Id (Quality_Manager.Release_Policy.Read_Regular_File (Config));
      Grant.Inspection := Id ("inspection");
      Grant.Policy_SHA256 := Id ("effective");
      Grant.Native_Id := Id ("native");
      Grant.Source := Id ("source");
      Grant.Policy := Id ("owner");
      Grant.Toolchain := Id ("tools");
      Grant.Revision := 1;
      Grant.Issued := Interfaces.Unsigned_64 (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock));
      Grant.Expires := Grant.Issued + 300;
      A.Write_Signed (Approval, Secret, To_String (Contract.Verifier), Supervised.Document (Grant), Result);
      Assert (Result.Kind = R.Success, "sign supervised fixture");
      Attempt (R.Authorization_Required);
      Grant.Source := Id ("changed");
      Attempt (R.Integrity_Error);
   end;
   S.Open (DB, Root & "/store.db", True, Result);
   Assert (Result.Kind = R.Success, "open metrics store");
   for Case_Id in Scenario loop
      Check (Case_Id, (case Case_Id is
                         when Exact => R.Success,
                         when Below => R.Negative_Result,
                         when others => R.Integrity_Error));
   end loop;
   S.Close (DB, Result);
   Ada.Directories.Delete_Tree (Root);
end Check_Metrics;
