with Ada.Characters.Handling;
with Version.History;
with Version.Objects;

separate (Phase12_Native)
package body Inventory_Audits is
   function Key (K : Review) return String is
     (case K is
         when Backup_Review => "TASK-028", when Dependency_Review => "TASK-033",
         when Publication_Review => "TASK-029", when Graph_Review => "TASK-034",
         when Schedule_Review => "TASK-030", when Algorithms_Review => "TASK-035",
         when Restore_Review => "TASK-031",
         when Invalidation_Review => "TASK-036",
         when Drill_Review => "TASK-032",
         when Overlay_Review => "TASK-037",
         when Downstream_Review => "TASK-038",
         when Scheduling_Review => "TASK-039",
         when Reports_Review => "TASK-040",
         when Orchestration_Review => "TASK-041",
         when Notification_Review => "TASK-042",
         when Inbox_Review => "TASK-043",
         when Delivery_Review => "TASK-044",
         when Local_Review => "TASK-045",
         when Transport_Review => "TASK-046",
         when Summary_Review => "TASK-047",
         when Controls_Review => "TASK-048",
         when Capability_Review => "TASK-049",
         when Estimate_Review => "TASK-050",
         when Reservation_Review => "TASK-051",
         when Admission_Review => "TASK-052",
         when Deferral_Review => "TASK-053",
         when Explanation_Review => "TASK-054",
         when Health_Review => "TASK-055",
         when Supervisor_Review => "TASK-056",
         when Gating_Review => "TASK-057",
         when Supervision_Review => "TASK-058",
         when Contract_Review => "TASK-059",
         when Workflow_Review => "TASK-060",
         when Stages_Review => "TASK-061",
         when Metrics_Review => "TASK-062",
         when Signatures_Review => "TASK-063");
   type Review_List is array (Positive range <>) of Review;
   Chain : constant Review_List :=
     [Dependency_Review, Graph_Review, Algorithms_Review, Invalidation_Review,
      Overlay_Review, Downstream_Review, Scheduling_Review, Reports_Review];

   Supervision_Parts : constant Review_List :=
     [Notification_Review,
      Inbox_Review,
      Delivery_Review,
      Local_Review,
      Transport_Review,
      Summary_Review,
      Controls_Review,
      Capability_Review,
      Estimate_Review,
      Reservation_Review,
      Admission_Review,
      Deferral_Review,
      Explanation_Review,
      Health_Review,
      Supervisor_Review,
      Gating_Review];

   function Supervision_Member (Dependency : String) return Review is
   begin
      for Part of Supervision_Parts loop
         if Key (Part) = Dependency then
            return Part;
         end if;
      end loop;
      raise Program_Error with "unexpected supervision prerequisite";
   end Supervision_Member;

   function Member (Dependency : String) return Review is
   begin
      for Part of Chain loop
         if Key (Part) = Dependency then
            return Part;
         end if;
      end loop;
      raise Program_Error with "unexpected orchestration prerequisite";
   end Member;

   function Completed_Call (Part : Review) return String is
     (case Part is
         when Dependency_Review => "INV-000032", when Graph_Review => "INV-000034",
         when Algorithms_Review => "INV-000036", when Invalidation_Review => "INV-000038",
         when Overlay_Review => "INV-000041", when Downstream_Review => "INV-000042",
         when Scheduling_Review => "INV-000043", when Reports_Review => "INV-000044",
         when Notification_Review => "INV-000046",
         when Inbox_Review => "INV-000047",
         when Delivery_Review => "INV-000048",
         when Local_Review => "INV-000049",
         when Transport_Review => "INV-000050",
         when Summary_Review => "INV-000051",
         when Controls_Review => "INV-000052",
         when Capability_Review => "INV-000053",
         when Estimate_Review => "INV-000054",
         when Reservation_Review => "INV-000055",
         when Admission_Review => "INV-000056",
         when Deferral_Review => "INV-000057",
         when Explanation_Review => "INV-000058",
         when Health_Review => "INV-000059",
         when Supervisor_Review => "INV-000060",
         when Gating_Review => "INV-000061",
         when others => raise Program_Error);

   function Proof_Path (K : Review) return String is ("docs/phase12/" & Label (K) & "-inventory-proof.json");
   function Frozen (K : Review) return String is
     (if K = Drill_Review then "b933679c0a4466a974a99aa524d14c4c2acbb82c787059720ffcf7b01f7cecfb"
      elsif K = Signatures_Review then "f94d010c1a4ea0eaa81b6a446745e26a07961987032c0eabae17e937b76123d1"
      elsif K = Metrics_Review then "1feccbbd8c37c3db376677eb9edc0f9285e9121805d80a902af9ca81c9517231"
      elsif K = Stages_Review then "31d2786ca5e4edb6276dc2b950fa62ef45b9f8818bd0e85d418d19c530d3a600"
      elsif K = Workflow_Review then "58e5143d6c69a1d0d975d4289ccfdd095fa40e830c8308a28cae5aa95ff04b5b"
      elsif K = Contract_Review then "c9b1003df96c577b5e6a24d8162da02a4ecdc9a771ff0975b6a9d2c4a957d347"
      elsif K = Supervision_Review then "bea2d70d604d6ca19b3ad4a4a6e90ecaa12721b25e5947c5b99aa219980311aa"
      elsif K = Gating_Review then "111754776460696b52de727d8ff03f57965775fe43ec0db33ea1e3c807fc2a98"
      elsif K = Supervisor_Review then "ebe084372f3cf0bd4cbdd01d7bb21cafb46dd42817f3b1aaef65c639332b6fa2"
      elsif K = Health_Review then "89f98e5a428e9c85563ca3cf3611c32d1ad08ce37601519239dbb0d0f1bb9f5f"
      elsif K = Explanation_Review then "287480178a45bd6bf3045484c376ca84d7aee4f1f20f59481f1574f7ef77954f"
      elsif K = Deferral_Review then "908b42d027b66c62e285435653db9e910e20e8c7c12eb6dc5b19ac684ea36a5a"
      elsif K = Admission_Review then "2487e1b73607c88b84e2e520db74bbb0898a52a19b5218b858c37dff39d9e5ba"
      elsif K = Reservation_Review then "c22fb157e87ab6f80676cae4cb71df260b71d09608819b7a2a24b283d30d1cd4"
      elsif K = Estimate_Review then "d709354f6d38106efec5c2f38e25940b4470dfd7eff80d3ece90b3650f4a9660"
      elsif K = Capability_Review then "125cfbd47bdaeefe9d4d6a92405843504f7657cfa39e6ef1c58b387838488f07"
      elsif K = Controls_Review then "628de02e23508b9e11122c95f7f24fb6fceafb8dbc8109c92c490896cf880488"
      elsif K = Summary_Review then "164ab23731566a8e1c70e220c589d94d4dcb313ff02210ba912fd60893f6028d"
      elsif K = Transport_Review then "c1723d641b4a1512092b221fb637771e00b2edbb9f96428e0c6f4da1073cbf74"
      elsif K = Local_Review then "668943c7e77af31041c22e5c37026d22986cf296a1abed7f90276d93b787b10d"
      elsif K = Delivery_Review then "a8c9b025c9b44fdfa79bd1399f3998d08acfbd48d173970b2a52ed202fb2f2c7"
      elsif K = Inbox_Review then "4a47668d7abd6efeedc0cd1099adc8f4172ec59b84d717bb36f036f33d9202e9"
      elsif K = Notification_Review then "df8fb7b418c585f81f94ac45eae9acc01d40469752ab00af8c81fdd24971fa14"
      elsif K = Orchestration_Review then "4c0e859bf480654350b58c22cd5b04bb25bba4c079d12d7e6df82e98ec202b05"
      elsif K = Reports_Review then "7c47947fce9d21e71f34f7d8c40fdc221c699d9c807b731148a58c336b3745a6"
      elsif K = Scheduling_Review then "0405b1631251d7c18ff16f7d9620e9c70cd77095978a80216aedd31b1657835e"
      elsif K = Downstream_Review then "9a49d98220d347f3d03bab422710aed65b413f4ea716c96d9d7cf0a2c802556d"
      elsif K = Overlay_Review then "6628dedaa7a976b52377ff92226b73891eb2671c18d0982b49dfd85370088183"
      elsif K = Restore_Review then "f1b3afe10fb7110f6c3caf1e873f7db88c868245ffddc25c2d0e6f9ded9cefe4"
      elsif K = Invalidation_Review then "b6cb696d7240bc7f9bbc578e2110f1e0ec0b21bf6a1fb631521bf96cd2ad61af"
      elsif K = Schedule_Review then "1877eb4b089f262307ba201447433915e3f6c147dec32c17b200a2662c445e69"
      elsif K = Algorithms_Review then "764ed27e02ee98195f3683fc94be3e29645b2aa846c7d0a5e66d40cf3e4e927d"
      elsif K = Publication_Review then "4d3dfc333e48bb20083f453cd818a261ac248145c30911fd35e1e57226df54fe"
      elsif K = Graph_Review then "cc205eaacb1f7cc26a939b0959d34675a3adf450bf4914b3f247a5f72adaf551"
      elsif K = Backup_Review then "500289bf06a5b3d3ed033fd83e93154d9ba4dd23891180987f52aa5e3f428ea7"
      else "65051ad20d5fa86ca36e8b10a0949c68a564636e661e3a7ff5e14a796baca404");
   function Prior (K : Review) return String is
     (case K is
         when Backup_Review => Snapshot_Id, when Dependency_Review => Safety_Id,
         when Publication_Review => Id (Backup_Review), when Graph_Review => Id (Dependency_Review),
         when Schedule_Review => Id (Publication_Review), when Algorithms_Review => Id (Graph_Review),
         when Restore_Review => Id (Publication_Review),
         when Invalidation_Review => Id (Algorithms_Review),
         when Drill_Review => Id (Restore_Review),
         when Overlay_Review => Id (Invalidation_Review),
         when Downstream_Review => Id (Overlay_Review),
         when Scheduling_Review => Id (Downstream_Review),
         when Reports_Review => Id (Scheduling_Review),
         when Orchestration_Review => Id (Reports_Review),
         when Notification_Review => Id (Drill_Review),
         when Inbox_Review => Id (Notification_Review),
         when Delivery_Review => Id (Inbox_Review),
         when Local_Review => Id (Delivery_Review),
         when Transport_Review => Id (Local_Review),
         when Summary_Review => Id (Inbox_Review),
         when Controls_Review => Id (Summary_Review),
         when Capability_Review => Id (Drill_Review),
         when Estimate_Review => Id (Capability_Review),
         when Reservation_Review => Id (Estimate_Review),
         when Admission_Review => Id (Reservation_Review),
         when Deferral_Review => Id (Admission_Review),
         when Explanation_Review => Id (Deferral_Review),
         when Health_Review => Id (Explanation_Review),
         when Supervisor_Review => Id (Health_Review),
         when Gating_Review => Id (Supervisor_Review),
         when Supervision_Review => Id (Gating_Review),
         when Contract_Review => Id (Supervision_Review),
         when Workflow_Review => Id (Contract_Review),
         when Stages_Review => Id (Workflow_Review),
         when Metrics_Review => Id (Stages_Review),
         when Signatures_Review => Id (Metrics_Review));
   function Prior_Audit (K : Review) return String is
     (case K is
         when Backup_Review => Snapshot_Document, when Dependency_Review => Safety_Document,
         when Publication_Review => Audit (Backup_Review), when Graph_Review => Audit (Dependency_Review),
         when Schedule_Review => Audit (Publication_Review), when Algorithms_Review => Audit (Graph_Review),
         when Restore_Review => Audit (Publication_Review),
         when Invalidation_Review => Audit (Algorithms_Review),
         when Drill_Review => Audit (Restore_Review),
         when Overlay_Review => Audit (Invalidation_Review),
         when Downstream_Review => Audit (Overlay_Review),
         when Scheduling_Review => Audit (Downstream_Review),
         when Reports_Review => Audit (Scheduling_Review),
         when Orchestration_Review => Audit (Reports_Review),
         when Notification_Review => Audit (Drill_Review),
         when Inbox_Review => Audit (Notification_Review),
         when Delivery_Review => Audit (Inbox_Review),
         when Local_Review => Audit (Delivery_Review),
         when Transport_Review => Audit (Local_Review),
         when Summary_Review => Audit (Inbox_Review),
         when Controls_Review => Audit (Summary_Review),
         when Capability_Review => Audit (Drill_Review),
         when Estimate_Review => Audit (Capability_Review),
         when Reservation_Review => Audit (Estimate_Review),
         when Admission_Review => Audit (Reservation_Review),
         when Deferral_Review => Audit (Admission_Review),
         when Explanation_Review => Audit (Deferral_Review),
         when Health_Review => Audit (Explanation_Review),
         when Supervisor_Review => Audit (Health_Review),
         when Gating_Review => Audit (Supervisor_Review),
         when Supervision_Review => Audit (Gating_Review),
         when Contract_Review => Audit (Supervision_Review),
         when Workflow_Review => Audit (Contract_Review),
         when Stages_Review => Audit (Workflow_Review),
         when Metrics_Review => Audit (Stages_Review),
         when Signatures_Review => Audit (Metrics_Review));
   function Prior_Call (K : Review) return String is
     (case K is
         when Backup_Review => "INV-000030", when Dependency_Review => "INV-000022",
         when Publication_Review => "INV-000031", when Graph_Review => "INV-000032",
         when Schedule_Review => "INV-000033", when Algorithms_Review => "INV-000034",
         when Restore_Review => "INV-000033",
         when Invalidation_Review => "INV-000036",
         when Drill_Review => "INV-000037",
         when Overlay_Review => "INV-000038",
         when Downstream_Review => "INV-000041",
         when Scheduling_Review => "INV-000042",
         when Reports_Review => "INV-000043",
         when Orchestration_Review => "INV-000044",
         when Notification_Review => "INV-000039",
         when Inbox_Review => "INV-000046",
         when Delivery_Review => "INV-000047",
         when Local_Review => "INV-000048",
         when Transport_Review => "INV-000049",
         when Summary_Review => "INV-000047",
         when Controls_Review => "INV-000051",
         when Capability_Review => "INV-000039",
         when Estimate_Review => "INV-000053",
         when Reservation_Review => "INV-000054",
         when Admission_Review => "INV-000055",
         when Deferral_Review => "INV-000056",
         when Explanation_Review => "INV-000057",
         when Health_Review => "INV-000058",
         when Supervisor_Review => "INV-000059",
         when Gating_Review => "INV-000060",
         when Supervision_Review => "INV-000061",
         when Contract_Review => "INV-000062",
         when Workflow_Review => "INV-000063",
         when Stages_Review => "INV-000064",
         when Metrics_Review => "INV-000065",
         when Signatures_Review => "INV-000066");
   function Binding (K : Review) return String is
     (Id (K) & " " & Key (K) & " " & Prior (K) & " " & Prior_Call (K)
      & " production_credit=false activation_authorized=false");
   function Profile (K : Review; Owner_Only : Boolean := False) return String is
     ("receipts[timeout=600, keep=whole]: tools/bin/phase12_native check-" & Label (K)
      & (if Owner_Only then "-owner " else "-audit ") & Proof_Path (K) & " " & Frozen (K));

   procedure Check_Source (Root, Revision, Expected : String; Count : Natural) is
      Repo : constant Version.Repository.Repository_Handle := Version.Repository.Open_Git_Dir
        (Version.Repository.Resolve_Git_Dir (Root));
      Paths : Sets.Set;
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
      use type Ada.Directories.File_Kind;
      procedure Visit (Path : String) is
         Search : Ada.Directories.Search_Type;
         Child : Ada.Directories.Directory_Entry_Type;
      begin
         Ada.Directories.Start_Search (Search, Root & "/" & Path, "*");
         while Ada.Directories.More_Entries (Search) loop
            Ada.Directories.Get_Next_Entry (Search, Child);
            declare
               Name : constant String := Ada.Directories.Simple_Name (Child);
               Next : constant String := Path & "/" & Name;
            begin
               if Name not in "." | ".." then
                  Check (not GNAT.OS_Lib.Is_Symbolic_Link (Root & "/" & Next), "unexpected source link");
                  if Ada.Directories.Kind (Child) = Ada.Directories.Directory then
                     Visit (Next);
                  elsif Name'Length > 4 and then Name (Name'Last - 3 .. Name'Last) in ".adb" | ".ads" then
                     Check (Ada.Directories.Kind (Child) = Ada.Directories.Ordinary_File, "unsafe source");
                     Paths.Insert (Next);
                  end if;
               end if;
            end;
         end loop;
         Ada.Directories.End_Search (Search);
      end Visit;
   begin
      Check (Version.History.Is_Ancestor
               (Repo, Version.Objects.To_Object_Id (Revision),
                Version.Objects.To_Object_Id (Version.Refs.Current_Commit_Id (Repo))),
             "qualified revision is not in the owner history");
      Visit ("src");
      Check (Natural (Paths.Length) = Count, "production source set changed");
      for Name of Paths loop
         GNAT.SHA256.Update (Hash, GNAT.SHA256.Digest (Read_Text (Root & "/" & Name)) & "  " & Name & ASCII.LF);
      end loop;
      Check (GNAT.SHA256.Digest (Hash) = Expected, "qualified production sources changed");
   end Check_Source;

   procedure Evidence (K : Review; Proof, Expected : String; With_Audit : Boolean) is
      Doc : D.Document;
      Problem : Jsonlib.Errors.Error_Info;
      Bytes : constant String := Read_Text (Proof);
      Summary : constant String := Read_Text ("docs/phase12/" & Label (K) & "-inventory-coverage.txt");
      function Field (Name : String) return String is (Doc.As_String (Doc.Member (Doc.Root, Name)));
      procedure Producer (Name : String) is
      begin
         Check_Source ("/home/bent/Projekte/Ada/" & Name, Field (Name & "_revision"), Field (Name & "_sha256"),
                       Natural (Doc.As_Integer (Doc.Member (Doc.Root, Name & "_count"))));
      end Producer;
      function Image (Value : Natural) return String is (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Both));
   begin
      Check (Ada.Directories.Full_Name (Proof) = Ada.Directories.Full_Name (Proof_Path (K))
             and then Expected = Frozen (K) and then GNAT.SHA256.Digest (Bytes) = Frozen (K), "proof mismatch");
      Jsonlib.Parsers.Parse
        (Bytes, Doc, Problem, (Max_Depth => 8, Max_Length => 16_384, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Check (not Jsonlib.Errors.Failed (Problem) and then Field ("task") = Id (K)
             and then Field ("native_id") = Key (K)
             and then Field ("prior_sha256") = GNAT.SHA256.Digest (Read_Text (Prior_Audit (K)))
             and then Field ("coverage_sha256") = GNAT.SHA256.Digest (Summary), "changed qualification evidence");
      if K in Drill_Review | Overlay_Review | Downstream_Review | Scheduling_Review | Reports_Review then
         Producer ("ada_quality");
      end if;
      if K = Health_Review then
         Check (Field ("controls_audit_sha256") = GNAT.SHA256.Digest (Read_Text (Audit (Controls_Review))),
                "changed notification controls audit");
      end if;
      if K = Capability_Review then
         Producer ("hostkit");
         Producer ("model_runner");
         Phase12_Snapshot.Verify_Producer ("model_runner", Field ("model_runner_revision"),
                                          Field ("model_runner_coverage"));
      end if;
      if K in Notification_Review | Capability_Review then
         Check (Field ("config_audit_sha256") = GNAT.SHA256.Digest (Read_Text (Config_Document)),
                "changed production configuration audit");
      end if;
      if K >= Contract_Review then
         Check (Field ("schema_sha256") =
                  GNAT.SHA256.Digest (Read_Text ("schemas/production-qualification-v1.schema.json")),
                "changed production qualification schema");
      end if;
      if K = Contract_Review then
         Check (Field ("safety_audit_sha256") = GNAT.SHA256.Digest (Read_Text (Safety_Document))
                and then Field ("drill_audit_sha256") = GNAT.SHA256.Digest (Read_Text (Audit (Drill_Review)))
                and then Field ("orchestration_audit_sha256") =
                  GNAT.SHA256.Digest (Read_Text (Audit (Orchestration_Review))),
                "changed production contract prerequisite");
      end if;
      if K = Supervision_Review then
         for Part of Supervision_Parts loop
            Check (Field (Label (Part) & "_audit_sha256") = GNAT.SHA256.Digest (Read_Text (Audit (Part))),
                   "changed Supervision prerequisite " & Id (Part));
         end loop;
      end if;
      if K = Orchestration_Review then
         for Part of Chain loop
            Check (Field (Label (Part) & "_audit_sha256") = GNAT.SHA256.Digest (Read_Text (Audit (Part))),
                   "changed orchestration prerequisite " & Id (Part));
         end loop;
         Evidence (Dependency_Review, Proof_Path (Dependency_Review), Frozen (Dependency_Review), False);
         for Name of F.Name_Lists.Vector'(["improve", "model_runner", "ada_quality_summary"]) loop
            Producer (Name);
            Phase12_Snapshot.Verify_Producer (Name, Field (Name & "_revision"), Field (Name & "_coverage"));
         end loop;
      end if;
      if K = Drill_Review then
         Producer ("improve");
         Producer ("ada_quality_summary");
         Producer ("model_runner");
         Check (Field ("service_sha256") = GNAT.SHA256.Digest (Read_Text (Service_Document))
                and then Field ("onboarding_sha256") = GNAT.SHA256.Digest (Read_Text (Onboarding_Document))
                and then Field ("schedule_sha256") = GNAT.SHA256.Digest (Read_Text (Audit (Schedule_Review))),
                "changed recovery drill prerequisite");
      end if;
      declare
         Counts : constant Phase12_Baseline.Coverage_Counts := Phase12_Baseline.Read_Coverage
           (Summary, Field ("source_fingerprint"), Field ("toolchain_fingerprint"));
      begin
         Check (Field ("coverage") = Image (Counts.Covered) & "/" & Image (Counts.Total),
                "qualification counts differ");
      end;
      Check_Source ("/home/bent/Projekte/Ada/" & Field ("owner"), Field ("revision"),
                    Field ("source_manifest_sha256"), Natural (Doc.As_Integer (Doc.Member (Doc.Root, "source_count"))));
      if With_Audit then
         declare
            Content : constant String := Read_Text (Audit (K));
            Lower : constant String := Ada.Characters.Handling.To_Lower (Content);
            procedure Contains (Value : String) is
            begin
               Check (Ada.Strings.Fixed.Index (Lower, Value) /= 0, "missing inventory audit value: " & Value);
            end Contains;
         begin
            Check (F.Lines_Of (Content).Contains (Binding (K)), "missing inventory binding line");
            for Name of F.Name_Lists.Vector'
              (["owner", "revision", "coverage", "source_manifest_sha256", "coverage_sha256", "source_fingerprint"])
            loop
               Contains (Field (Name));
            end loop;
            for Word of F.Name_Lists.Vector'
              (["sha-256", "production", "evidence",
                (case K is
                    when Drill_Review => "discov", when Overlay_Review => "candidate",
                    when Downstream_Review => "mandatory",
                    when Scheduling_Review => "priorit",
                    when Reports_Review => "candidate", when Orchestration_Review => "cycle",
                    when Notification_Review => "severity",
                    when Inbox_Review => "inbox",
                    when Delivery_Review => "retry",
                    when Local_Review => "local",
                    when Transport_Review => "authority",
                    when Summary_Review => "daily",
                    when Controls_Review => "acknowledge",
                    when Capability_Review => "memory",
                    when Estimate_Review => "capacity",
                    when Reservation_Review => "lease",
                    when Admission_Review => "scheduler",
                    when Deferral_Review => "restart",
                    when Explanation_Review => "decision",
                    when Health_Review => "model",
                    when Supervisor_Review => "process",
                    when Gating_Review => "health",
                    when Supervision_Review => "restart",
                    when Contract_Review => "threshold",
                    when Workflow_Review => "workflow",
                    when Stages_Review => "stage",
                    when Metrics_Review => "metrics",
                    when Signatures_Review => "report",
                    when Restore_Review => "restore", when Invalidation_Review => "mutable",
                    when Schedule_Review => "retention", when Algorithms_Review => "closure", when others => "git"),
                (case K is
                    when Drill_Review => "assessment", when Overlay_Review => "local",
                    when Downstream_Review => "consumer",
                    when Scheduling_Review => "lease",
                    when Reports_Review => "impact", when Orchestration_Review => "lease",
                    when Notification_Review => "replay",
                    when Inbox_Review => "restart",
                    when Delivery_Review => "attempt",
                    when Local_Review => "journal",
                    when Transport_Review => "transport",
                    when Summary_Review => "weekly",
                    when Controls_Review => "approval",
                    when Capability_Review => "unknown",
                    when Estimate_Review => "unknown",
                    when Reservation_Review => "capacity",
                    when Admission_Review => "capacity",
                    when Deferral_Review => "cancel",
                    when Explanation_Review => "status",
                    when Health_Review => "integrity",
                    when Supervisor_Review => "heartbeat",
                    when Gating_Review => "inbox",
                    when Supervision_Review => "transport",
                    when Contract_Review => "revision",
                    when Workflow_Review => "execution",
                    when Stages_Review => "replay",
                    when Metrics_Review => "replay",
                    when Signatures_Review => "digest",
                    when Restore_Review => "staging", when Invalidation_Review => "archive",
                    when Schedule_Review => "prun", when Algorithms_Review => "cycle",
                    when Backup_Review => "uuid", when Publication_Review => "manifest", when others => "mutable"),
                (case K is
                    when Drill_Review => "replay", when Overlay_Review => "manifest",
                    when Downstream_Review => "integration",
                    when Scheduling_Review => "graph",
                    when Reports_Review => "graph", when Orchestration_Review => "restart",
                    when Notification_Review => "periodic",
                    when Inbox_Review => "replay",
                    when Delivery_Review => "restart",
                    when Local_Review => "replay",
                    when Transport_Review => "receipt",
                    when Summary_Review => "restart",
                    when Controls_Review => "inbox",
                    when Capability_Review => "capacity",
                    when Estimate_Review => "defer",
                    when Reservation_Review => "fence",
                    when Admission_Review => "worker",
                    when Deferral_Review => "fence",
                    when Explanation_Review => "reservation",
                    when Health_Review => "assessment",
                    when Supervisor_Review => "identity",
                    when Gating_Review => "integrity",
                    when Supervision_Review => "integrity",
                    when Contract_Review => "safety",
                    when Workflow_Review => "verification",
                    when Stages_Review => "chain",
                    when Metrics_Review => "safety",
                    when Signatures_Review => "signature",
                    when Restore_Review => "identity", when Invalidation_Review => "evidence",
                    when Schedule_Review => "preview", when Algorithms_Review => "reverse",
                    when Backup_Review => "candidate", when Publication_Review => "atomic", when others => "archive")])
            loop
               Contains (Word);
            end loop;
         end;
      end if;
   end Evidence;

   procedure Authority (K : Review; Settings : F.Records.Item) is
      Prefix : constant String := "map.permission.kind." & Kind (K) & ".";
   begin
      Check (F.Records.Get (Settings, "profile." & Kind (K)) = Profile (K)
             and then F.Records.Get (Settings, "profile." & Kind (K) & "_owner")
               = Profile (K, Owner_Only => True)
             and then F.Records.Get (Settings, "scalar.task.profile." & Kind (K)) = Kind (K)
             and then Canonical_Set (F.Records.Get (Settings, "set.task.gates." & Kind (K)))
               = Canonical_Set (Programme_Gates), "inventory audit requires its frozen owner and seven gates");
      Check (F.Records.Get (Settings, Prefix & "write_source") = "roots=" & Audit (K)
             and then F.Records.Get (Settings, Prefix & "read_source")
               = "roots=" & Audit (K) & "|" & Proof_Path (K)
             and then F.Records.Get (Settings, Prefix & "write_specs") = "off"
             and then F.Records.Get (Settings, Prefix & "run_tests") = "profiles=" & Kind (K),
             "inventory audit file or independent verification authority changed");
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "run_build", "run_static_analysis", "execute_external_process", "create_children",
          "request_integration", "use_network"])
      loop
         Check (F.Records.Get (Settings, Prefix & Capability) = "off", "inventory audit capability changed");
      end loop;
      Check (F.Records.Get (Settings, "scalar.task.isolation." & Kind (K)) = "project"
             and then F.Records.Get (Settings, "scalar.task.max_seconds." & Kind (K)) = "1200"
             and then Canonical_Set (F.Records.Get (Settings, "map.model." & Kind (K)))
               = Canonical_Set ("context=16384,reserve=8192,overhead=4096,tools=true"),
             "inventory audit isolation, execution cap or model policy changed");
   end Authority;

   procedure Input (K : Review; Fields : in out F.Tasks.Field_Map) is
   begin
      Fields.Include ("kind", Kind (K));
      Fields.Include ("title", Id (K) & ": Audit qualified " & Label (K) & " inventory");
      Fields.Include ("repository", "[""quality_manager""]");
      Fields.Include ("entry_files", "[{""repository"":""quality_manager"",""path"":""" & Proof_Path (K)
                      & """},{""repository"":""quality_manager"",""path"":""" & Audit (K) & """}]");
      Fields.Include ("verification", "[""independent exact owner qualification and captured inventory audit""]");
      Fields.Include ("evidence", "Record the qualified owner revision, measured complete coverage, evidence manifest "
                      & "and preceding native work. This qualification provides "
                      & "no operational authority.");
   end Input;

   procedure Register_Fields (K : Review; Fields : in out F.Tasks.Field_Map) is
      Existing, Settings : F.Records.Item;
   begin
      if not Task_Ids.Contains (Id (K)) then return; end if;
      F.Tasks.Definition (Native, Task_Ids (Id (K)), Existing, Status);
      Must ("read inventory audit registration");
      if Task_Field (Existing, "kind") /= Kind (K) then return; end if;
      F.Configurations.Read (Native, Settings, Status);
      Must ("read inventory audit authority");
      Authority (K, Settings);
      Input (K, Fields);
   end Register_Fields;

   procedure Captured (K : Review) is
      Selected : Unbounded_String;
      Definition, Runtime, Settings, Invocation : F.Records.Item;
      Found : Natural := 0;
   begin
      for Task_Key of F.Tasks.List (Native) loop
         F.Tasks.Definition (Native, Task_Key, Definition, Status);
         Must ("read captured inventory task identity");
         if Task_Field (Definition, "phase12_id") = Id (K)
           and then F.Tasks.State_Of (Native, Task_Key) not in "rejected" | "cancelled"
         then
            Check (Length (Selected) = 0, "inventory task identity is ambiguous");
            Check (Task_Field (Definition, "kind") = Kind (K), "inventory audit has not been admitted");
            Selected := To_Unbounded_String (Task_Key);
         end if;
      end loop;
      Check (To_String (Selected) = Key (K), "wrong native inventory task");
      Check (F.Tasks.State_Of (Native, To_String (Selected)) in "verification" | "complete",
             "inventory completion requires successful captured native work");
      F.Configurations.Read (Native, Settings, Status);
      Must ("read captured inventory authority");
      Authority (K, Settings);
      F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Runtime, Status);
      Must ("read captured inventory generation");
      Check (F.Records.Get (Runtime, "generation") /= "0"
             and then F.Records.Get (Runtime, "changed_files") = Audit (K)
             and then Ada.Directories.Exists (Audit (K)),
             "inventory audit was not captured by native work");
      for Name of F.Stores.Names (Native, F.Invocations_Area) loop
         F.Stores.Read (Native, F.Invocations_Area, Name, Invocation, Status);
         Must ("read captured model invocation binding");
         if F.Records.Get (Invocation, "schema_id") = "model.invocation"
           and then F.Records.Get (Invocation, "task") = To_String (Selected)
           and then F.Records.Get (Invocation, "generation") = F.Records.Get (Runtime, "generation")
         then
            Check (F.Records.Get (Invocation, "state") = "completed"
                   and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result")
                   and then F.Records.Get (Invocation, "agent") = F.Records.Get (Runtime, "active_agent")
                   and then F.Records.Get (Invocation, "result_contract") = "work_claim"
                   and then F.Records.Get (Invocation, "resolved.max_steps") = "24"
                   and then F.Records.Get (Invocation, "resolved.max_seconds") = "1200"
                   and then F.Records.Get (Invocation, "resolved.verification_profile") = Kind (K),
                   "inventory completion requires the successful bounded model invocation");
            Found := Found + 1;
         end if;
      end loop;
      Check (Found = 1, "inventory completion requires one exact current-generation model invocation");
   end Captured;


   procedure Prepare (K : Review) is
      Owner_Profile : constant String := Kind (K) & "_owner";
      Root : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (3));
      Proof : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (5));
      Model : constant String := Ada.Directories.Full_Name (Ada.Command_Line.Argument (6));
      Definition : constant String := Profile (K);
      Owner_Definition : constant String := Profile (K, Owner_Only => True);
      Current : F.Records.Item;
      Values, Changes : F.Configurations.Value_Maps.Map;
      Planned : F.Configurations.Change_Plan;
      Revision : Natural;
      Change : F.Stores.Transaction;
      Fields : F.Tasks.Field_Map;
      Selected : Unbounded_String;

      Required_Kind : constant String :=
        (case K is
            when Backup_Review => Snapshot_Kind, when Dependency_Review => Safety_Kind,
            when Publication_Review => Kind (Backup_Review), when Graph_Review => Kind (Dependency_Review),
            when Schedule_Review => Kind (Publication_Review), when Algorithms_Review => Kind (Graph_Review),
            when Restore_Review => Kind (Publication_Review),
            when Invalidation_Review => Kind (Algorithms_Review),
            when Drill_Review => Kind (Restore_Review),
            when Overlay_Review => Kind (Invalidation_Review),
            when Downstream_Review => Kind (Overlay_Review),
            when Scheduling_Review => Kind (Downstream_Review),
            when Reports_Review => Kind (Scheduling_Review),
            when Orchestration_Review => Kind (Reports_Review),
            when Notification_Review => Kind (Drill_Review),
            when Inbox_Review => Kind (Notification_Review),
            when Delivery_Review => Kind (Inbox_Review),
            when Local_Review => Kind (Delivery_Review),
            when Transport_Review => Kind (Local_Review),
            when Summary_Review => Kind (Inbox_Review),
            when Controls_Review => Kind (Summary_Review),
            when Capability_Review => Kind (Drill_Review),
            when Estimate_Review => Kind (Capability_Review),
            when Reservation_Review => Kind (Estimate_Review),
            when Admission_Review => Kind (Reservation_Review),
            when Deferral_Review => Kind (Admission_Review),
            when Explanation_Review => Kind (Deferral_Review),
            when Health_Review => Kind (Explanation_Review),
            when Supervisor_Review => Kind (Health_Review),
            when Gating_Review => Kind (Supervisor_Review),
            when Supervision_Review => Kind (Gating_Review),
            when Contract_Review => Kind (Supervision_Review),
            when Workflow_Review => Kind (Contract_Review),
            when Stages_Review => Kind (Workflow_Review),
            when Metrics_Review => Kind (Stages_Review),
            when Signatures_Review => Kind (Metrics_Review));
      Required_Key : constant String :=
        (case K is
            when Backup_Review => "TASK-027", when Dependency_Review => "TASK-019",
            when Publication_Review => Key (Backup_Review), when Graph_Review => Key (Dependency_Review),
            when Schedule_Review => Key (Publication_Review), when Algorithms_Review => Key (Graph_Review),
            when Restore_Review => Key (Publication_Review),
            when Invalidation_Review => Key (Algorithms_Review),
            when Drill_Review => Key (Restore_Review),
            when Overlay_Review => Key (Invalidation_Review),
            when Downstream_Review => Key (Overlay_Review),
            when Scheduling_Review => Key (Downstream_Review),
            when Reports_Review => Key (Scheduling_Review),
            when Orchestration_Review => Key (Reports_Review),
            when Notification_Review => Key (Drill_Review),
            when Inbox_Review => Key (Notification_Review),
            when Delivery_Review => Key (Inbox_Review),
            when Local_Review => Key (Delivery_Review),
            when Transport_Review => Key (Local_Review),
            when Summary_Review => Key (Inbox_Review),
            when Controls_Review => Key (Summary_Review),
            when Capability_Review => Key (Drill_Review),
            when Estimate_Review => Key (Capability_Review),
            when Reservation_Review => Key (Estimate_Review),
            when Admission_Review => Key (Reservation_Review),
            when Deferral_Review => Key (Admission_Review),
            when Explanation_Review => Key (Deferral_Review),
            when Health_Review => Key (Explanation_Review),
            when Supervisor_Review => Key (Health_Review),
            when Gating_Review => Key (Supervisor_Review),
            when Supervision_Review => Key (Gating_Review),
            when Contract_Review => Key (Supervision_Review),
            when Workflow_Review => Key (Contract_Review),
            when Stages_Review => Key (Workflow_Review),
            when Metrics_Review => Key (Stages_Review),
            when Signatures_Review => Key (Metrics_Review));
      procedure Prerequisites is

         Task_Definition : F.Records.Item;
         Seen : Sets.Set;
      begin
         Selected := Null_Unbounded_String;
         for Task_Key of F.Tasks.List (Native) loop
            F.Tasks.Definition (Native, Task_Key, Task_Definition, Status);
            Must ("read inventory prerequisite identity");
            if Task_Field (Task_Definition, "phase12_id") = Id (K)
              and then F.Tasks.State_Of (Native, Task_Key) not in "rejected" | "cancelled"
            then
               Check (Length (Selected) = 0, "inventory task identity is ambiguous");
               Selected := To_Unbounded_String (Task_Key);
               Check (F.Records.Get (Task_Definition, "kind") in "phase12_program" | Kind (K),
                      "inventory admission cannot replace an unrelated task kind");
               Check (F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")).Length =
                        (if K in Drill_Review | Contract_Review then 4
                         elsif K in Notification_Review | Capability_Review
                         | Health_Review then 2
                         elsif K = Supervision_Review then Supervision_Parts'Length
                         elsif K = Orchestration_Review then Chain'Length else 1),
                      "inventory audit must retain the completed native owner prerequisite");
               for Dependency of F.Lines_Of (F.Records.Get (Task_Definition, "depends_on")) loop
                  Check (F.Tasks.State_Of (Native, Dependency) = "complete",
                         "inventory audit waits for an incomplete native owner audit");
                  declare
                     Definition : F.Records.Item;
                     Safety : constant Boolean := K = Contract_Review and then Dependency = "TASK-019";
                     Drill : constant Boolean := K = Contract_Review and then Dependency = Key (Drill_Review);
                     Cycle : constant Boolean := K = Contract_Review and then Dependency = Key (Orchestration_Review);
                     Controls : constant Boolean := K = Health_Review and then Dependency = Key (Controls_Review);
                     Configuration : constant Boolean :=
                       K in Notification_Review | Capability_Review and then Dependency = "TASK-020";
                     Service : constant Boolean := K = Drill_Review and then Dependency = "TASK-023";
                     Onboarding : constant Boolean := K = Drill_Review and then Dependency = "TASK-026";
                     Schedule : constant Boolean := K = Drill_Review and then Dependency = Key (Schedule_Review);
                     Part : constant Review :=
                       (if K = Supervision_Review then Supervision_Member (Dependency)
                        elsif K = Orchestration_Review then Member (Dependency)
                                                else Reports_Review);
                     Expected_Generation : constant String :=
                       (if K = Downstream_Review or else Part = Overlay_Review then "2" else "1");
                     Expected_Key : constant String :=
                       (if Configuration then "TASK-020"
                        elsif Controls then Key (Controls_Review)
                        elsif Safety then "TASK-019"
                        elsif Drill then Key (Drill_Review)
                        elsif Cycle then Key (Orchestration_Review)
                        elsif K in Orchestration_Review | Supervision_Review then Key (Part)
                        elsif Service or Onboarding or Schedule then Dependency else Required_Key);
                     Expected_Id : constant String :=
                       (if Configuration then Config_Id
                        elsif Controls then Id (Controls_Review)
                        elsif Safety then Safety_Id
                        elsif Drill then Id (Drill_Review)
                        elsif Cycle then Id (Orchestration_Review)
                        elsif K in Orchestration_Review | Supervision_Review then Id (Part)
                        elsif Service then Service_Id elsif Onboarding then Onboarding_Id
                        elsif Schedule then Id (Schedule_Review) else Prior (K));
                     Expected_Kind : constant String :=
                       (if Configuration then Config_Kind
                        elsif Controls then Kind (Controls_Review)
                        elsif Safety then Safety_Kind
                        elsif Drill then Kind (Drill_Review)
                        elsif Cycle then Kind (Orchestration_Review)
                        elsif K in Orchestration_Review | Supervision_Review then Kind (Part)
                        elsif Service then Service_Kind elsif Onboarding then Onboarding_Kind
                        elsif Schedule then Kind (Schedule_Review) else Required_Kind);
                     Expected_Audit : constant String :=
                       (if Configuration then Config_Document
                        elsif Controls then Audit (Controls_Review)
                        elsif Safety then Safety_Document
                        elsif Drill then Audit (Drill_Review)
                        elsif Cycle then Audit (Orchestration_Review)
                        elsif K in Orchestration_Review | Supervision_Review then Audit (Part)
                        elsif Service then Service_Document elsif Onboarding then Onboarding_Document
                        elsif Schedule then Audit (Schedule_Review) else Prior_Audit (K));
                     Expected_Call : constant String :=
                       (if Configuration then "INV-000023"
                        elsif Controls then "INV-000052"
                        elsif Safety then "INV-000022"
                        elsif Drill then "INV-000039"
                        elsif Cycle then "INV-000045"
                        elsif K in Orchestration_Review | Supervision_Review then Completed_Call (Part)
                        elsif Service then "INV-000026" elsif Onboarding then "INV-000029"
                        elsif Schedule then "INV-000035" else Prior_Call (K));
                  begin
                     F.Tasks.Definition (Native, Dependency, Definition, Status);
                     Must ("read exact inventory prerequisite component");
                     Check (Task_Field (Definition, "phase12_id") = Expected_Id
                            and then not Seen.Contains (Task_Field (Definition, "phase12_id")),
                            "inventory prerequisite is not the unique native owner audit");
                     Check (Dependency = Expected_Key
                            and then F.Records.Get (Definition, "kind") = Expected_Kind
                            and then F.Tasks.Gate_Names (Native, Expected_Kind).Length = 7,
                            "inventory prerequisite requires the exact seven-gate native owner audit");
                     declare
                        Runtime, Invocation : F.Records.Item;
                     begin
                        F.Stores.Read (Native, F.Tasks_Area, Dependency & ".state", Runtime, Status);
                        Must ("read exact completed owner generation");
                        F.Stores.Read (Native, F.Invocations_Area, Expected_Call, Invocation, Status);
                        Must ("read actual prerequisite model invocation");
                        Check (F.Records.Get (Runtime, "generation") = Expected_Generation
                               and then F.Records.Get (Runtime, "changed_files") = Expected_Audit
                               and then F.Records.Get (Invocation, "schema_id") = "model.invocation"
                               and then F.Records.Get (Invocation, "task") = Dependency
                               and then F.Records.Get (Invocation, "generation") = Expected_Generation
                               and then F.Records.Get (Invocation, "state") = "completed"
                               and then F.Records.Get (Invocation, "result") = F.Records.Get (Runtime, "last_result"),
                               "inventory prerequisite differs from retained actual native owner work");
                     end;
                     Seen.Insert (Task_Field (Definition, "phase12_id"));
                  end;
               end loop;
            end if;
         end loop;
         Check (To_String (Selected) = Key (K), "wrong native inventory task");
         Check (F.Tasks.State_Of (Native, To_String (Selected)) in "candidate" | "accepted",
                "inventory admission requires an idle unexecuted task");
         F.Stores.Read (Native, F.Tasks_Area, To_String (Selected) & ".state", Task_Definition, Status);
         Must ("read unexecuted inventory generation");
         Check (F.Records.Get (Task_Definition, "generation") = "0",
                "inventory admission cannot reset an execution generation");
      end Prerequisites;

      procedure Existing_Authority is
      begin
         F.Configurations.Read (Native, Current, Status);
         Must ("read existing inventory admission authority");
         Check_Config_Authority (Current);
         Check (F.Records.Get (Current, "map.permission.kind.phase12_program.write_source") = "off"
                and then F.Records.Get (Current, "scalar.work.model") = Model,
                "inventory admission requires unchanged generic write denial and the qualified model");
         Check (Profile (K) = Definition,
                "inventory admission differs from the prequalified producer binding");
         for Cursor in Values.Iterate loop
            declare
               Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
               Value : constant String := F.Configurations.Value_Maps.Element (Cursor);
            begin
               Check (not F.Records.Has (Current, Name)
                      or else Canonical_Set (F.Records.Get (Current, Name)) = Canonical_Set (Value),
                      "inventory audit configuration conflict: " & Name);
            end;
         end loop;
      end Existing_Authority;

      procedure Apply is
      begin
         if Changes.Is_Empty then return; end if;
         F.Configurations.Plan_Change (Native, Changes, Planned, Status);
         Must ("plan bounded inventory configuration");
         F.Configurations.Reconfigure (Native, Planned, Revision, Status);
         Must ("record bounded inventory configuration");
         Changes.Clear;
         F.Configurations.Read (Native, Current, Status);
         Must ("read prepared inventory configuration");
      end Apply;
   begin
      Check (Root = Ada.Directories.Current_Directory, "inventory preparation must run in its programme root");
      Check (Proof = Root & "/" & Proof_Path (K), "inventory proof must use its protected programme path");
      Check (Ada.Directories.Exists (Model), "qualified inventory audit model is absent");
      Validate (Ada.Command_Line.Argument (2));
      Check (not Ada.Directories.Exists (Audit (K)), "inventory audit document already exists");
      F.Stores.Open_To_Read (Native, Root, Status);
      Must ("open read-only inventory admission preflight");
      Prerequisites;
      F.Configurations.Read (Native, Current, Status);
      Must ("read inventory admission kind contract");
      Values.Include ("task_kind." & Kind (K), F.Records.Get (Current, "task_kind.phase12_program"));
      Values.Include ("profile." & Kind (K), Definition);
      Values.Include ("profile." & Kind (K) & "_owner", Owner_Definition);
      Values.Include ("scalar.task.profile." & Kind (K), Kind (K));
      Values.Include ("scalar.task.max_seconds." & Kind (K), "1200");
      Values.Include ("map.model." & Kind (K), "context=16384,reserve=8192,overhead=4096,tools=true");
      Values.Include ("set.task.gates." & Kind (K), Programme_Gates);
      Values.Include ("scalar.task.isolation." & Kind (K), "project");
      Values.Include ("map.permission.kind." & Kind (K) & ".write_source",
                      "roots=" & Audit (K));
      Values.Include ("map.permission.kind." & Kind (K) & ".read_source",
                      "roots=" & Audit (K) & "|" & Proof_Path (K));
      Values.Include ("map.permission.kind." & Kind (K) & ".run_tests", "profiles=" & Kind (K));
      for Capability of F.Name_Lists.Vector'
        (["read_specs", "write_specs", "run_build", "run_static_analysis", "execute_external_process",
          "create_children",
          "request_integration", "use_network"])
      loop
         Values.Include ("map.permission.kind." & Kind (K) & "." & Capability, "off");
      end loop;
      Existing_Authority;
      F.Stores.Close (Native);
      Evidence (K, Proof, Frozen (K), False);
      declare
         Recovery : F.Stores.Recovery_Report;
         Evidence : Unbounded_String;
         Passed : Boolean;
      begin
         F.Stores.Open (Native, Root, Recovery, Status);
         Must ("open independently checked inventory owner context");
         Prerequisites;
         Existing_Authority;
         if not F.Records.Has (Current, "profile." & Kind (K) & "_owner") then
            Changes.Include ("profile." & Kind (K) & "_owner", Owner_Definition);
            if not F.Lines_Of (F.Records.Get (Current, "list.verification.full"))
              .Contains (Owner_Profile)
            then
               Changes.Include ("list.verification.full",
                                F.Records.Get (Current, "list.verification.full")
                                & ASCII.LF & Owner_Profile);
            end if;
            Apply;
         end if;
         Change := F.Stores.No_Changes;
         F.Verification.Run_Profile
           (Native, Change, Owner_Profile, "", Evidence, Passed, Status);
         Must ("independently verify qualified inventory owner receipt");
         F.Stores.Commit (Native, Change, Status);
         Must ("retain independent inventory owner verification");
         Check (Passed, "qualified inventory owner verification failed: " & To_String (Evidence));
         F.Stores.Close (Native);
      end;
      Open_Project (Root, Ada.Command_Line.Argument (4));
      Register;
      Prerequisites;
      Existing_Authority;
      if not F.Records.Has (Current, "task_kind." & Kind (K)) then
         Changes.Include ("task_kind." & Kind (K), Values ("task_kind." & Kind (K)));
         Apply;
      end if;
      if not F.Records.Has (Current, "profile." & Kind (K)) then
         Changes.Include ("profile." & Kind (K), Definition);
      end if;
      if not F.Lines_Of (F.Records.Get (Current, "list.verification.full")).Contains (Kind (K)) then
         Changes.Include ("list.verification.full",
                          F.Records.Get (Current, "list.verification.full") & ASCII.LF & Kind (K));
      end if;
      Apply;
      for Cursor in Values.Iterate loop
         declare
            Name : constant String := F.Configurations.Value_Maps.Key (Cursor);
         begin
            if not F.Records.Has (Current, Name) then
               Changes.Include (Name, F.Configurations.Value_Maps.Element (Cursor));
            end if;
         end;
      end loop;
      Apply;
      Authority (K, Current);
      Input (K, Fields);
      Fields.Include
        ("notes", "Read only the proof once. Create the missing audit directly with write_file. "
         & "Do not inspect source, binaries, earlier audits or directories. Create the expected missing audit "
         & "without trying to read it first. Write only " & Audit (K) & ". Read "
         & Proof_Path (K) & " directly. Begin with this exact standalone binding line: "
         & Binding (K) & ASCII.LF
         & "Copy each of these six proof fields exactly into the audit: owner, revision, coverage (as a fraction), "
         & "source_manifest_sha256, coverage_sha256 and source_fingerprint. Use the complete values without wrapping. "
         & (if K = Backup_Review then "Explain cooperative holds, drive UUID, Git, candidate evidence and SHA-256. "
            elsif K = Publication_Review then "Explain manifest checks, Git evidence, SHA-256 and atomic rename. "
            elsif K = Graph_Review then "Explain mutable Git, archive identities, SHA-256 and generation evidence. "
            elsif K = Drill_Review then "Explain discovery, assessment, restore replay and SHA-256 evidence. "
            elsif K = Signatures_Review then
              "Use the words report, digest, signature, production, evidence and SHA-256. Explain the checks. "
            elsif K = Metrics_Review then
              "Use the words metrics, replay, safety, production, evidence and SHA-256. Explain the checks. "
            elsif K = Stages_Review then
              "Use the words stage, replay, chain, production, evidence and SHA-256. Explain the checks. "
            elsif K = Workflow_Review then
              "Use the words workflow, execution, verification, production, evidence and SHA-256. Explain the checks. "
            elsif K = Contract_Review then
              "Use the words threshold, revision, safety, production, evidence and SHA-256. Explain the checks. "
            elsif K = Supervision_Review then
              "Use the words restart, transport, integrity, production, evidence and SHA-256. Explain the checks. "
            elsif K = Gating_Review then
              "Use the words health, inbox, integrity, production, evidence and SHA-256. Explain the checks. "
            elsif K = Supervisor_Review then
              "Use the words process, heartbeat, identity, production, evidence and SHA-256. Explain the checks. "
            elsif K = Health_Review then
              "Use the words model, integrity, assessment, production, evidence and SHA-256. Explain the checks. "
            elsif K = Explanation_Review then
              "Use the words decision, status, reservation, production, evidence and SHA-256. Explain the checks. "
            elsif K = Deferral_Review then
              "Use the words restart, cancel, fence, production, evidence and SHA-256. Explain the checks. "
            elsif K = Admission_Review then
              "Use the words scheduler, capacity, worker, production, evidence and SHA-256. Explain the checks. "
            elsif K = Reservation_Review then
              "Use the words lease, capacity, fence, production, evidence and SHA-256. Explain the checks. "
            elsif K = Estimate_Review then
              "Use the words capacity, unknown, defer, production, evidence and SHA-256. Explain the checks. "
            elsif K = Capability_Review then
              "Use the words memory, unknown, capacity, production, evidence and SHA-256. Explain the checks. "
            elsif K = Controls_Review then
              "Use the words acknowledge, approval, inbox, production, evidence and SHA-256. Explain the checks. "
            elsif K = Summary_Review then
              "Use the words daily, weekly, restart, production, evidence and SHA-256. Explain the checks. "
            elsif K = Transport_Review then
              "Use the words authority, transport, receipt, production, evidence and SHA-256. Explain the checks. "
            elsif K = Local_Review then
              "Use the words local, journal, replay, production, evidence and SHA-256. Explain the checks. "
            elsif K = Delivery_Review then
              "Use the words retry, attempt, restart, production, evidence and SHA-256. Explain the checks. "
            elsif K = Inbox_Review then
              "Use the words inbox, restart, replay, production, evidence and SHA-256. Explain the checks. "
            elsif K = Notification_Review then
              "Use the literal words severity, replay, periodic, production, evidence and SHA-256. Explain identities. "
            elsif K = Orchestration_Review then
              "Use the literal words cycle, lease, restart, production, evidence and SHA-256. Explain the checks. "
            elsif K = Reports_Review then "Explain graph, candidate and impact checks. Include SHA-256 evidence. "
            elsif K = Scheduling_Review then "Explain priority, lease and graph checks. Include SHA-256 evidence. "
            elsif K = Downstream_Review then "Include the words mandatory consumer integration and SHA-256 evidence. "
            elsif K = Overlay_Review then "Explain candidate isolation, local pins, manifest and SHA-256 evidence. "
            elsif K = Restore_Review then "Explain restore staging, identity checks and SHA-256 evidence. "
            elsif K = Invalidation_Review then "Explain mutable pins, archive isolation and SHA-256 evidence. "
            elsif K = Schedule_Review then "Explain retention, prune preview, SHA-256 evidence and lease recovery. "
            elsif K = Algorithms_Review then "Explain reverse lookup, cycles, bounds and SHA-256 closure evidence. "
            else "Explain mutable source identities, Git pins, archive digests, SHA-256 and stale evidence. ")
         & "Use only facts in the proof. Report production line coverage. Do not infer extra guarantees. "
         & "The measurements give no production or activation credit. Do not execute commands or change other files. "
         & "After write_file succeeds, send a separate final answer with these three fields on separate lines: "
         & "status: done; summary: one line on the audit; changed_files: " & Audit (K) & ".");
      Change := F.Stores.No_Changes;
      F.Tasks.Revise (Native, Change, To_String (Selected), Fields, Status);
      Must ("bind inventory audit to independently qualified evidence");
      if F.Tasks.State_Of (Native, To_String (Selected)) = "candidate" then
         F.Tasks.Move (Native, Change, To_String (Selected), "accepted",
                       "qualified bounded inventory receipt audit",
                       Status => Status, Actor => F.Transitions.User);
         Must ("accept independently qualified inventory audit");
      end if;
      F.Stores.Commit (Native, Change, Status);
      Must ("commit inventory audit definition and acceptance together");
      Check (F.Tasks.Ready (Native, To_String (Selected)).Ready, "bounded inventory audit is not natively ready");
      Check_Consistency;
      Ada.Text_IO.Put_Line ("inventory audit ready: " & To_String (Selected) & "; seven native gates retained");
      F.Stores.Close (Native);
   end Prepare;

end Inventory_Audits;
