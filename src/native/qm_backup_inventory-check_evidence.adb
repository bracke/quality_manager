with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Model_Runner.Framework.Records;
with Quality_Manager.Candidates;
with Quality_Manager.Project_Onboarding;

separate (QM_Backup_Inventory)
procedure Check_Evidence
  (Sources : Bindings; Data : Ada_Quality_Summary.Repository.Snapshot;
   Registered : Projects; Runner : String; Maximum_Items : Positive;
   Count : out Natural) is
   package Onboarding renames Quality_Manager.Project_Onboarding;
   package Candidates renames Quality_Manager.Candidates;
   package Listing renames Hostkit.Directory_Listing;
   package Records renames Model_Runner.Framework.Records;
   use type Listing.Entry_Kind;
   use type Paths.Set;
   package Exports is new Ada.Containers.Indefinite_Ordered_Maps (String, Candidates.Native_Identity,
                                                                "=" => Candidates."=");
   Verified : Exports.Map;
   Rows : constant Ada_Quality.Reporting.Project_Vectors.Vector :=
     Ada_Quality_Summary.Repository.Projects (Data, Include_Removed => False);
   Store : DB.Store;
   Status, Closed : R.Operation_Result;
   Items : DB.Entity_Vectors.Vector;
   Native : NS.Store;
   Error : Model_Runner.Errors.Error_Info;

   procedure Verify (Project : Binding; Id, Home : String) is
      Output : constant String := Run
        (Runner, To_String (Project.Path), [U ("work"), U ("candidate-status"), U ("--project"), Project.Path,
                                           U ("--candidate-id"), U (Id), U ("--format"), U ("json")]);
      Doc : Jsonlib.Documents.Document;
      Problem : Jsonlib.Errors.Error_Info;
      Meta : Jsonlib.Documents.Node;
      function Field (Name : String) return Text is (U (Doc.As_String (Doc.Member (Meta, Name))));
      Value : Candidates.Native_Identity;
   begin
      Jsonlib.Parsers.Parse
        (Output, Doc, Problem,
         (Max_Depth => 16, Max_Length => 4_194_304, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Problem), "invalid native candidate response");
      Meta := Doc.Root;
      Require (Doc.As_Integer (Doc.Member (Meta, "schema_version")) = 1 and then Field ("kind") = "candidate-export"
               and then Field ("contract") = "native-candidate-v1" and then Field ("source_root") = Home & "/" & Id
               & "/tree", "unsupported native candidate response");
      Meta := Doc.Member (Meta, "metadata");
      Require (Field ("id") = Id and then Field ("project") = Project.Identity, "foreign native candidate");
      Value.Project_Id := Project.Identity;
      Value.Task_Id := Field ("task");
      Value.Workspace_Id := Field ("workspace");
      Value.Invocation_Id := Field ("invocation");
      Value.Generation := Interfaces.Unsigned_64'Value (To_String (Field ("generation")));
      Verified.Insert (Id, Value);
   end Verify;

   procedure Read_Project (Index : Positive) is
      Project : Binding renames Registered (Index);
      Root : constant String := To_String (Project.Path);
      Home : constant String := Root & "/" & F.State_Directory & "/runtime/candidates";
      Saved : Onboarding.Snapshot;
      Intent, Outcome, Trees : Paths.Set;
      Entries : Listing.Entry_Vectors.Vector;
      Rec : Records.Item;
   begin
      Onboarding.Read (Store, (Sources (Assessment).Identity, Rows (Index).Id, Rows (Index).Path), Saved, Status);
      Require (Status.Kind = R.Not_Found or else (Status.Kind = R.Success and then Onboarding.Ready (Saved)
               and then Onboarding.Native_Identity (Saved) = Project.Identity), "native onboarding mismatch");
      NS.Open_To_Read (Native, Root, Error);
      Require (Model_Runner.Errors.Is_Ok (Error) and then NS.Project_Id (Native) = Project.Identity,
               "registered native owner changed");
      for Name of NS.Names (Native, F.Results_Area) loop
         NS.Read (Native, F.Results_Area, Name, Rec, Error);
         Require (Model_Runner.Errors.Is_Ok (Error), "unreadable native result");
         declare
            Producer : constant String := Records.Get (Rec, "producer");
            Id : constant String := Records.Get (Rec, "summary");
         begin
            if Ada.Strings.Fixed.Index (Producer, "model_runner.candidate-export/") = 1 then
               Require (Id'Length = 64 and then (for all Ch of Id => Ch in 'a' .. 'f' | '0' .. '9'),
                        "invalid export identity");
               if Producer = "model_runner.candidate-export/1/intent" then Intent.Insert (Id);
               elsif Producer = "model_runner.candidate-export/1/outcome" then Outcome.Insert (Id);
               else raise Refused with "unknown export record";
               end if;
            end if;
         end;
      end loop;
      NS.Close (Native);
      if D.Exists (Home) or else Hostkit.Fs.Is_Link (Home) then
         Check_Path (Home);
         Require (Listing.List (Home, Entries) and then Natural (Entries.Length) <= Maximum_Items,
                  "cannot enumerate native candidates");
         for Child of Entries loop
            Require (Child.Kind = Listing.Directory, "unexpected candidate storage");
            Trees.Insert (Child.Name);
         end loop;
      end if;
      Require (Trees = Intent and then Trees = Outcome, "unresolved or orphaned candidate export");
      for Id of Trees loop
         Verify (Project, Id, Home);
      end loop;
   end Read_Project;

   procedure Check_Unexported (Expected : Candidates.Native_Identity) is
      Workspace, Call, Manifest, Agent : Records.Item;
      Generation : constant String := Ada.Strings.Fixed.Trim (Expected.Generation'Image, Ada.Strings.Both);
      procedure Read (Area : F.Area; Name : String; Rec : out Records.Item) is
      begin
         Require (NS.Is_Name (Name), "invalid execution reference");
         NS.Read (Native, Area, Name, Rec, Error);
         Require (Model_Runner.Errors.Is_Ok (Error), "missing execution record: " & Name);
      end Read;
   begin
      for Project of Registered loop
         if Project.Identity = Expected.Project_Id then
            NS.Open_To_Read (Native, To_String (Project.Path), Error);
            Require (Model_Runner.Errors.Is_Ok (Error) and then NS.Project_Id (Native) = Expected.Project_Id,
                     "execution owner mismatch");
            Read (F.Workspaces_Area, To_String (Expected.Workspace_Id), Workspace);
            Read (F.Invocations_Area, To_String (Expected.Invocation_Id), Call);
            Read (F.Invocations_Area, "manifest." & Records.Get (Call, "context_manifest"), Manifest);
            Read (F.Runtime_Area, "agent." & Records.Get (Workspace, "agent"), Agent);
            Require (Records.Get (Workspace, "task") = Expected.Task_Id
                     and then Records.Get (Workspace, "generation") = Generation
                     and then Records.Get (Call, "task") = Expected.Task_Id
                     and then Records.Get (Call, "generation") = Generation
                     and then Records.Get (Call, "agent") = Records.Get (Workspace, "agent")
                     and then Records.Get (Agent, "invocation") = Expected.Invocation_Id, "execution mismatch");
            NS.Close (Native);
            return;
         end if;
      end loop;
      raise Refused with "missing execution owner";
   end Check_Unexported;

   procedure Check_Reference (Key : String) is
      Value : Candidates.Evidence;
      Payload : Text;
      Active : constant String := "candidate:";
      Retired : constant String := "retired-candidate:";
   begin
      if Ada.Strings.Fixed.Index (Key, Active) = 1 then
         DB.Read_Candidate (Store, Key (Key'First + Active'Length .. Key'Last), Value, Status);
      else
         Require (Ada.Strings.Fixed.Index (Key, Retired) = 1 and then Key'Length > Retired'Length + 65
                  and then Key (Key'Last - 64) = ':', "unknown candidate record");
         DB.Read_Retired_Candidate (Store, Key (Key'First + Retired'Length .. Key'Last - 65),
                                    Key (Key'Last - 63 .. Key'Last), Value, Status);
      end if;
      Require (Status.Kind = R.Success and then
               (for some Project of Registered => Project.Identity = Value.Native.Project_Id),
               "missing candidate owner");
      if Length (Value.Candidate_Id) > 0 then
         Require (Verified.Contains (To_String (Value.Candidate_Id)), "missing native candidate");
         declare
            Actual : constant Candidates.Native_Identity := Verified.Element (To_String (Value.Candidate_Id));
         begin
            Require (Actual.Project_Id = Value.Native.Project_Id and then Actual.Task_Id = Value.Native.Task_Id
                     and then Actual.Generation = Value.Native.Generation
                     and then Actual.Workspace_Id = Value.Native.Workspace_Id
                     and then Actual.Invocation_Id = Value.Native.Invocation_Id, "candidate execution mismatch");
         end;
      else
         Check_Unexported (Value.Native);
      end if;
      if Length (Value.Qualification_Digest) > 0 then
         DB.Read_Qualification (Store, To_String (Value.Qualification_Digest), Payload, Status);
         Require (Status.Kind = R.Success, "missing qualification");
      end if;
      if Length (Value.Integration_Operation) > 0 then
         DB.Read_Integration_Context (Store, To_String (Value.Integration_Operation), Payload, Status);
         Require (Status.Kind = R.Success, "missing integration evidence");
         if Length (Value.Final_Verification) > 0 then
            DB.Read_Work_Recovery_Context (Store, To_String (Value.Work_Id), Payload, Status);
            Require (Status.Kind in R.Success | R.Not_Found, "invalid recovery evidence");
         end if;
      end if;
   end Check_Reference;
begin
   DB.Open (Store, To_String (Sources (Coordinator).Path), False, Status, Require_Existing => True);
   Require (Status.Kind = R.Success and then DB.Identity (Store) = Sources (Coordinator).Identity,
            "cannot inspect candidate references");
   for Index in Registered'Range loop
      Read_Project (Index);
   end loop;
   DB.List (Store, DB.Candidate_Record, Items, Maximum_Items, Status);
   Require (Status.Kind = R.Success, "incomplete candidate list");
   for Item of Items loop
      Check_Reference (To_String (Item.Entity_Key));
   end loop;
   Count := Natural (Verified.Length);
   DB.Close (Store, Closed);
   Require (Closed.Kind = R.Success, "cannot close candidate reader");
exception
   when others =>
      NS.Close (Native);
      DB.Close (Store, Closed);
      raise;
end Check_Evidence;
