with GNAT.SHA256;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;

separate (Quality_Manager.Storage)
procedure Commit_Project_Onboarding
  (Item : in out Store; Project : Quality_Manager.Identities.Project_Key;
   Expected_Metadata_SHA256, Metadata_JSON, Event_Key, Event_JSON, Request_SHA256 : String;
   Result : out Operation_Result) is
   package D renames Jsonlib.Documents;
   use type D.Value_Kind;
   Guard : Serialization (Item.Gate'Access);
   pragma Unreferenced (Guard);
   Tx : Database.Transactions.Transaction;
   Status : Database.Status.Result;
   Current, Prior_Event, New_Event : Stored_Entity;
   Metadata, Event, Document, Key_Doc : D.Document;
   New_Project : Boolean := False;
   Next_Id : Positive := Item.Next_Id;
   Reference : constant String := GNAT.SHA256.Digest (Metadata_JSON);
   Content_Key : constant String := "onboarding-content:" & Reference;
   Key : constant String := Project_Record_Key (Project);
   Invalid_Input : exception;

   procedure Require (Condition : Boolean) is
   begin
      if not Condition then raise Invalid_Input; end if;
   end Require;
   procedure Parse (Text : String; Doc : in out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Text, Doc, Error,
         (Max_Depth => 16, Max_Length => 1_048_576, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error) and then Doc.Kind (Doc.Root) = D.Object_Value);
   end Parse;
   function Text (Doc : D.Document; Name : String) return String is
      Node : constant D.Node := Doc.Member (Doc.Root, Name);
   begin
      Require (D.Is_Present (Node) and then Doc.Kind (Node) = D.String_Value);
      return Doc.As_String (Node);
   end Text;
   function Canonical (Doc : D.Document; Node : D.Node) return String is
     (Jsonlib.Serializers.To_String (Doc, Node, (Sort_Members => True, others => <>)));

   procedure Read_Current is
      Node : D.Node;
   begin
      Find_In_Transaction (Item, Tx, Key, Current, Status);
      if Status.Code = Database.Status.Not_Found then
         New_Project := True;
         Document.Set_Root (Document.New_Object);
         Document.Set_Member (Document.Root, "project", Document.Copy (Key_Doc, Key_Doc.Root));
         Document.Set_Member (Document.Root, "last_assessment_run", Document.New_Integer (0));
         Document.Set_Member (Document.Root, "last_source_fingerprint", Document.New_String (""));
         Current :=
           (Internal_Id => Item.Next_Id, Kind => Project_Record, Entity_Key => To_Unbounded_String (Key),
            State => To_Unbounded_String ("ENABLED"), Payload => Null_Unbounded_String,
            Terminal => False, Generation => 1);
      else
         Require (Database.Status.Is_Ok (Status) and then Current.Kind = Project_Record and then not Current.Terminal);
         Parse (To_String (Current.Payload), Document);
         Node := Document.Member (Document.Root, "project");
         Require (D.Is_Present (Node) and then Document.Kind (Node) = D.Object_Value
                  and then Canonical (Document, Node) = Canonical (Key_Doc, Key_Doc.Root));
      end if;
      Node := Document.Member (Document.Root, "onboarding");
      Require
        ((not D.Is_Present (Node) and then Expected_Metadata_SHA256 = "")
         or else (D.Is_Present (Node) and then Document.Kind (Node) = D.String_Value
                  and then Document.As_String (Node) = Expected_Metadata_SHA256));
   end Read_Current;

   procedure Bind_Content is
      Row : Stored_Entity;
      Bytes : Unbounded_String;
   begin
      Find_In_Transaction (Item, Tx, Content_Key, Row, Status);
      if Database.Status.Is_Ok (Status) then
         Require (Row.Kind = Metadata_Record and then Row.Terminal and then Row.Generation = 1
                  and then To_String (Row.State) = "ONBOARDING_CONTENT_V1");
         Read_Blob (Item, Tx, Content_Key & ":payload", To_String (Row.Payload),
                    "project-onboarding-v1", Bytes, Result, Maximum => 1_048_576);
         Require (Result.Kind = Success and then To_String (Bytes) = Metadata_JSON);
      else
         Require (Status.Code = Database.Status.Not_Found);
         Status := Database.Status.Success;
         Store_Blob (Item, Tx, Content_Key & ":payload", Metadata_JSON, Next_Id, Status);
         Require (Database.Status.Is_Ok (Status));
         Row :=
           (Internal_Id => Next_Id, Kind => Metadata_Record, Entity_Key => To_Unbounded_String (Content_Key),
            State => To_Unbounded_String ("ONBOARDING_CONTENT_V1"),
            Payload => To_Unbounded_String (Blob_Reference (Metadata_JSON, "project-onboarding-v1")),
            Terminal => True, Generation => 1);
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Row);
         Next_Id := Next_Id + 1;
         Require (Database.Status.Is_Ok (Status));
      end if;
   end Bind_Content;

   procedure Write_Both is
   begin
      Bind_Content;
      Document.Set_Member (Document.Root, "onboarding", Document.New_String (Reference));
      Event.Set_Member (Event.Root, "snapshot", Event.New_String (Reference));
      Current.Payload := To_Unbounded_String (Jsonlib.Serializers.To_String (Document));
      Result := Validate_Entity (Current);
      Require (Result.Kind = Success);
      if New_Project then
         Current.Internal_Id := Next_Id;
         Next_Id := Next_Id + 1;
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, Current);
      else
         Require (Current.Generation < Interfaces.Unsigned_64'Last);
         Current.Generation := Current.Generation + 1;
         Status := Entity_Tables.Update (Tx, Item.DB, Item.Table, Current);
      end if;
      if Database.Status.Is_Ok (Status) then
         New_Event :=
           (Internal_Id => Next_Id, Kind => Event_Record,
            Entity_Key => To_Unbounded_String (Event_Key), State => To_Unbounded_String ("RECORDED"),
            Payload => To_Unbounded_String (Jsonlib.Serializers.To_String (Event)), Terminal => True, Generation => 1);
         Result := Validate_Entity (New_Event);
         Require (Result.Kind = Success);
         Status := Entity_Tables.Insert (Tx, Item.DB, Item.Table, New_Event);
         Next_Id := Next_Id + 1;
      end if;
      if Database.Status.Is_Ok (Status) then
         Status := Database.Transactions.Commit (Tx);
      else
         Database.Transactions.Rollback (Tx);
      end if;
      if Database.Status.Is_Ok (Status) then
         Item.Next_Id := Next_Id;
         Result := Make_Result (Success);
      else
         Result := Database_Failure (Status, "commit project preferences and immutable history");
      end if;
   end Write_Both;
begin
   Result := Make_Result (Invalid_Request, "complete fenced onboarding configuration required");
   Require (Length (Project.Quality_Database_Id) > 0
            and then Length (Project.Canonical_Path) > 0 and then Request_SHA256'Length = 64
            and then Ada.Strings.Fixed.Index (Event_Key, "onboarding-event:") = 1
            and then Item.Next_Id <= Positive'Last - 2);
   Parse (Metadata_JSON, Metadata);
   Parse (Event_JSON, Event);
   Require (Text (Metadata, "kind") = "project-onboarding-v1"
            and then Text (Event, "kind") = "project-onboarding-event-v1"
            and then Text (Event, "request_sha256") = Request_SHA256
            and then Metadata.As_Boolean (Metadata.Member (Metadata.Root, "configuration_only"))
            and then Event.As_Boolean (Event.Member (Event.Root, "configuration_only")));
   Key_Doc.Set_Root (Key_Doc.New_Object);
   Key_Doc.Set_Member
     (Key_Doc.Root, "quality_database_id", Key_Doc.New_String (To_String (Project.Quality_Database_Id)));
   Key_Doc.Set_Member
     (Key_Doc.Root, "quality_project_id", Key_Doc.New_Integer (Long_Long_Integer (Project.Quality_Project_Id)));
   Key_Doc.Set_Member (Key_Doc.Root, "canonical_path", Key_Doc.New_String (To_String (Project.Canonical_Path)));
   Begin_Write (Item, Tx, Result);
   if Result.Kind /= Success then return; end if;
   Find_In_Transaction (Item, Tx, Event_Key, Prior_Event, Status);
   if Database.Status.Is_Ok (Status) then
      Require (Prior_Event.Kind = Event_Record and then Prior_Event.Terminal);
      Parse (To_String (Prior_Event.Payload), Event);
      Require (Text (Event, "kind") = "project-onboarding-event-v1"
               and then Text (Event, "request_sha256") = Request_SHA256);
      Database.Transactions.Rollback (Tx);
      Result := Make_Result (Success, "exact onboarding operation already retained");
      return;
   end if;
   Require (Status.Code = Database.Status.Not_Found);
   Read_Current;
   Write_Both;
exception
   when Invalid_Input | Constraint_Error =>
      Database.Transactions.Rollback (Tx);
      Result := Make_Result
        (Invalid_Request, "onboarding request, replay or current metadata fence is inconsistent",
         "qm.onboarding.fence");
end Commit_Project_Onboarding;
