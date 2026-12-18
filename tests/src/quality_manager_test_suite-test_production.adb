with Quality_Manager.Maintenance.Supervised;
with Quality_Manager.Policies;
with Quality_Manager.Storage.Stages;
with Quality_Manager.Production;
with GNAT.SHA256;

separate (Quality_Manager_Test_Suite)
procedure Test_Production (Item : in out Fixture) is
   pragma Unreferenced (Item);
   package P renames Quality_Manager.Production;
   package R renames Quality_Manager.Results;
   function Id (Name : String) return P.Text is (To_Unbounded_String (GNAT.SHA256.Digest (Name)));
   Value : P.Binding;
   procedure Check_Metrics is separate;
begin
   Assert (P.Fingerprint (Value) = "", "empty contract");
   for Name in P.Repository loop
      Value.Sources (Name) := To_Unbounded_String (GNAT.SHA256.Digest (Name'Image) (1 .. 40));
   end loop;
   Value.Deployment := Id ("deployment");
   Value.Policy := Id ("policy");
   Value.Verifier := Id ("verifier");
   declare
      Bytes : constant String := P.Canonical (Value);
      Digest : constant String := P.Fingerprint (Value);
      Changed : String := Bytes;
      Copy : P.Binding := Value;
   begin
      Assert (P.Validate (Value, Bytes, Digest).Kind = R.Success, "exact contract");
      Assert (P.Validate (Value, "", Digest).Kind = R.Invalid_Request, "missing bytes");
      Assert (P.Validate (Value, Bytes, GNAT.SHA256.Digest ("wrong")).Kind = R.Integrity_Error, "wrong SHA");
      Changed (Ada.Strings.Fixed.Index (Changed, "95")) := '8';
      Assert (P.Validate (Value, Changed, GNAT.SHA256.Digest (Changed)).Kind = R.Incompatible_Contract,
              "lowered availability threshold");
      Changed := Bytes;
      Changed (Ada.Strings.Fixed.Index (Changed, ":1,") + 1) := '2';
      Assert (P.Validate (Value, Changed, Digest).Kind = R.Incompatible_Contract, "wrong version");
      for Name in P.Repository loop
         Copy := Value;
         Copy.Sources (Name) := To_Unbounded_String (String'(1 .. 40 => 'a'));
         Assert (P.Validate (Copy, Bytes, Digest).Kind = R.Incompatible_Contract, "revision substitution");
      end loop;
      Copy := Value;
      Copy.Policy := To_Unbounded_String (String'(1 .. 64 => '0'));
      Assert (P.Canonical (Copy) = "", "zero policy");
   end;
   declare
      package S renames Quality_Manager.Storage;
      package G renames S.Stages;
      use type G.Receipt;
      Path : constant String := "/tmp/qualification-stages.db";
      DB : S.Store;
      Result : R.Operation_Result;
      Run : constant String := To_String (Id ("test run"));
      Frozen : constant String := P.Fingerprint (Value);
      Current, Saved : G.Receipt;
      Previous : P.Text := To_Unbounded_String (Frozen);
      Changed : P.Binding := Value;
      procedure Save (Phase : G.Step; Bytes : String; Expected : R.Result_Kind) is
      begin
         G.Append (DB, Value, Run, Phase, To_String (Previous), Bytes, GNAT.SHA256.Digest (Bytes), Current, Result);
         Assert (Result.Kind = Expected, "stage " & Phase'Image & " " & Result.Kind'Image & " " & R.Message (Result));
      end Save;
   begin
      if Ada.Directories.Exists (Path) then Ada.Directories.Delete_File (Path); end if;
      S.Open (DB, Path, True, Result);
      Assert (Result.Kind = R.Success, "stage store");
      Save (G.Supervised, "missing", R.Not_Found);
      Save (G.Baseline, "", R.Invalid_Request);
      Save (G.Baseline, String'(1 .. G.Maximum_Evidence + 1 => 'x'), R.Invalid_Request);
      G.Append (DB, Value, Run, G.Baseline, Frozen, "changed", Frozen, Current, Result);
      Assert (Result.Kind = R.Invalid_Request, "substituted evidence");
      Previous := Id ("wrong");
      Save (G.Baseline, "invalid", R.Stale_Evidence);
      Previous := To_Unbounded_String (Frozen);
      for Phase in G.Step loop
         declare
            Bytes : constant String := Phase'Image & ASCII.NUL & ASCII.LF & String'(1 .. 709 => 'a');
         begin
            Save (Phase, Bytes, R.Success);
            Saved := Current;
            Save (Phase, Bytes, R.Success);
            Assert (Saved = Current and then Current.Evidence = Bytes, "exact stage replay");
            Save (Phase, "replacement", R.Stale_Evidence);
            Previous := Saved.Digest;
         end;
      end loop;
      S.Close (DB, Result);
      S.Open (DB, Path, False, Result, Require_Existing => True);
      Assert (Result.Kind = R.Success, "reopen stage store");
      G.Resolve (DB, Value, Run, G.Decision, Current, Result);
      Assert (Result.Kind = R.Success and then Current = Saved, "recover complete immutable stage chain");
      Changed.Verifier := Id ("another verifier");
      G.Resolve (DB, Changed, Run, G.Decision, Current, Result);
      Assert (Result.Kind = R.Integrity_Error and then Length (Current.Digest) = 0, "contract substitution refused");
      G.Resolve (DB, Value, "", G.Decision, Current, Result);
      Assert (Result.Kind = R.Invalid_Request, "missing run");
      S.Close (DB, Result);
      Ada.Directories.Delete_File (Path);
   end;
   Check_Metrics;
   declare
      package M renames Quality_Manager.Maintenance.Supervised;
      Grant : M.Request;
      Alerts : Quality_Manager.Storage.Store;
      Status : R.Operation_Result;
      Base : P.Text;
   begin
      Assert (M.Document (Grant) = "", "empty supervised request");
      Grant.Project := (Id ("db"), 1, To_Unbounded_String ("/project"));
      Grant.Coordinator := Id ("store");
      Grant.Deployment_Id := Id ("deployment");
      Grant.Config_SHA256 := Id ("config");
      Grant.Inspection := Id ("inspection");
      Grant.Policy_SHA256 := Id ("effective");
      Grant.Native_Id := Id ("native");
      Grant.Source := Id ("source");
      Grant.Policy := Id ("owner");
      Grant.Toolchain := Id ("tools");
      Grant.Revision := 1;
      Grant.Issued := 1;
      Grant.Expires := 3_601;
      Base := To_Unbounded_String (M.Document (Grant));
      Assert (Length (Base) > 64, "complete assessment grant");
      Grant.Operation := M.Resume_Planning;
      Assert (M.Document (Grant) = "", "resumption requires exact work");
      Grant.Work_Id := Id ("measured");
      Assert (M.Document (Grant) = "", "resumption requires a generation");
      Grant.Work_Generation := 1;
      Assert (M.Document (Grant)'Length > 64 and then Base /= M.Document (Grant), "distinct planning grant");
      declare
         Resume : constant String := M.Document (Grant);
      begin
         Grant.Work_Generation := 2;
         Assert (Resume /= M.Document (Grant), "generation substitution changes grant");
         Grant.Operation := M.Reconcile_Failure;
         Assert (M.Document (Grant) = "", "failure reconciliation requires the exact run");
         Grant.Failed_Run := 4;
         declare
            Receipt : constant String := M.Document (Grant);
         begin
            Assert (Receipt'Length > 64 and then Receipt /= Resume, "separate signed failure action");
            Grant.Failed_Run := 5;
            Assert (M.Document (Grant) /= Receipt, "failure action binds the exact run");
         end;
         Grant.Operation := M.Resume_Planning;
         Assert (M.Document (Grant) = "", "planning refuses a failure identity");
         Grant.Failed_Run := 0;
         Grant.Model_Id := Id ("model");
         Assert (M.Document (Grant) = "", "planning cannot request model execution");
      end;
      Grant.Operation := M.Assess_And_Plan;
      Grant.Model_Id := Null_Unbounded_String;
      Grant.Work_Id := Null_Unbounded_String;
      Grant.Work_Generation := 0;
      Grant.Revision := 2;
      Assert (Base /= M.Document (Grant), "onboarding substitution changes grant");
      Grant.Expires := 3_602;
      Assert (M.Document (Grant) = "", "refuse long-lived authority");
      Grant.Expires := 3_601;
      Grant.Operation := M.Execute_Approved;
      Assert (M.Document (Grant) = "", "execution requires exact identity");
      Grant.Work_Id := Id ("work");
      Grant.Model_Id := Id ("model");
      Grant.Work_Generation := 1;
      Assert (M.Document (Grant)'Length > 64, "complete isolated execution grant");
      M.Run (Grant, "", "", "", "", To_String (Id ("key")), Quality_Manager.Policies.Initial_Maximum,
             (others => <>), (others => <>), Alerts, Status);
      Assert (Status.Kind = R.Authorization_Required, "expired authority never opens stores");
   end;
end Test_Production;
