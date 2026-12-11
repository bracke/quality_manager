separate (Quality_Manager.Verification)
procedure Read_Assessment_Request
  (Store : in out Quality_Manager.Storage.Store;
   Operation : Quality_Manager.Identities.Operation_Id;
   Request : out Assessment_Request;
   Result : out Operation_Result) is
   Item : Quality_Manager.Storage.Stored_Entity;
   State : Quality_Manager.Journal.Journal_State;
   Doc : Jsonlib.Documents.Document;
   Root, Project : Jsonlib.Documents.Node;
   Version, Id : Natural;
   Kind, Caller : Unbounded_String;
   Complete : Boolean;
   Context : Unbounded_String;
   Encoded : Unbounded_String;
   package O renames Quality_Manager.Integrations.Quality.Operations;
   Bound : O.Binding;

   function Valid_Header return Boolean is
   begin
      Root := Doc.Root;
      if Doc.Kind (Root) /= Jsonlib.Documents.Object_Value then return False; end if;
      Project := Doc.Member (Root, "project");
      return Doc.Length (Root) = 10
        and then Jsonlib.Documents.Is_Present (Project)
        and then Doc.Kind (Project) = Jsonlib.Documents.Object_Value
        and then Doc.Length (Project) = 3
        and then Natural_Field (Doc, Root, "schema_version", Version) and then Version = 1
        and then String_Field (Doc, Root, "kind", Kind) and then To_String (Kind) = "assessment-context"
        and then String_Field (Doc, Root, "operation", Caller) and then To_String (Caller) = Number (Operation);
   end Valid_Header;

   function Valid_Context return Boolean is
     (String_Field (Doc, Root, "work_id", Request.Work_Id)
      and then String_Field (Doc, Root, "project_selector", Request.Project_Selector)
      and then String_Field (Doc, Root, "profile", Request.Profile)
      and then String_Field (Doc, Root, "source", Request.Candidate_Source)
      and then String_Field (Doc, Root, "policy", Request.Policy_Fingerprint)
      and then String_Field (Doc, Root, "toolchain", Request.Toolchain_Fingerprint));

   function Valid_Project return Boolean is
     (String_Field (Doc, Project, "database", Request.Project.Quality_Database_Id)
      and then String_Field (Doc, Project, "path", Request.Project.Canonical_Path)
      and then Natural_Field (Doc, Project, "id", Id) and then Id > 0);
begin
   Request := (Operation => 0, Project => (Null_Unbounded_String, 1, Null_Unbounded_String),
               others => Null_Unbounded_String);
   Read_Journal (Store, Operation, Item, State, Result);
   if Result.Kind /= Success then return; end if;
   if Journal_Value (Item, "kind") /= "authoritative-assessment-v2" then
      Result := Make_Result
        (Incompatible_Contract, "assessment journal has no recoverable caller context", "qm.verify.assessment-context");
      return;
   end if;
   Quality_Manager.Storage.Read_Operation_Binding
     (Store, Operation, Quality_Manager.Storage.Caller_Context, Context, Result);
   if Result.Kind /= Success then return; end if;
   Parse (To_String (Context), Doc, Result);
   if Result.Kind /= Success then return; end if;
   Complete := Valid_Header and then Valid_Context and then Valid_Project;
   if not Complete then
      Result := Make_Result
        (Incompatible_Contract, "incomplete assessment caller context", "qm.verify.assessment-context");
      return;
   end if;
   Request.Operation := Operation;
   Request.Project.Quality_Project_Id := Positive (Id);
   if Journal_Value (Item, "intent") /= Assessment_Intent (Request) then
      Result := Make_Result (Integrity_Error, "assessment context differs from intent", "qm.verify.assessment-context");
      return;
   end if;
   Quality_Manager.Storage.Read_Operation_Binding
     (Store, Operation, Quality_Manager.Storage.Producer_Request, Encoded, Result);
   if Result.Kind /= Success then return; end if;
   O.Decode_Request (To_String (Encoded), Bound, Result);
   if Result.Kind /= Success then return; end if;
   if not O.Matches
     (Bound, Request.Project,
      "qm:" & Quality_Manager.Storage.Identity (Store) & ":assessment:" & Number (Operation),
      "qm:" & Number (Operation) & ":" & Assessment_Intent (Request), To_String (Request.Candidate_Source),
      To_String (Request.Policy_Fingerprint), To_String (Request.Toolchain_Fingerprint))
   then
      Result := Make_Result
        (Integrity_Error, "assessment context differs from producer request", "qm.verify.assessment-binding");
   end if;
end Read_Assessment_Request;
