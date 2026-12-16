separate (Quality_Manager.Integrations.Quality)
procedure Discover_Eligible
  (Item : Adapter; Root, Expected_Database_Identity : String;
   Projects : out Project_Vectors.Vector;
   Result : out Quality_Manager.Results.Operation_Result) is
   package D renames Jsonlib.Documents;
   use Quality_Manager.Results;
   use type D.Value_Kind;
   Inventory, Discovery : D.Document;
   Eligible, Registered, Seen : Project_Vectors.Vector;
   Identity, Final_Identity, Inventory_JSON : Unbounded_String;
   Response : JSON_CLI.Response;
   Args : Processes.String_Vectors.Vector;
   Invalid : exception;

   procedure Require (Condition : Boolean) is
   begin
      if not Condition then raise Invalid; end if;
   end Require;

   function Member (Doc : D.Document; Node : D.Node; Key : String; Kind : D.Value_Kind) return D.Node is
      Value : constant D.Node := Doc.Member (Node, Key);
   begin
      Require (Doc.Kind (Node) = D.Object_Value);
      Require (D.Is_Present (Value));
      Require (Doc.Kind (Value) = Kind);
      return Value;
   end Member;

   function Text (Doc : D.Document; Node : D.Node; Key : String) return String is
     (Doc.As_String (Member (Doc, Node, Key, D.String_Value)));

   function Number (Doc : D.Document; Node : D.Node; Key : String) return Natural is
      N : constant Long_Long_Integer := Doc.As_Integer (Member (Doc, Node, Key, D.Integer_Value));
   begin
      Require (N in 0 .. Long_Long_Integer (Positive'Last));
      return Natural (N);
   end Number;

   procedure Parse (Value : String; Doc : out D.Document) is
      Error : Jsonlib.Errors.Error_Info;
   begin
      Jsonlib.Parsers.Parse
        (Value, Doc, Error,
         (Max_Depth => 32, Max_Length => 16 * 1_024 * 1_024, Duplicates => Jsonlib.Parsers.Refuse_Duplicates));
      Require (not Jsonlib.Errors.Failed (Error));
      Require (Doc.Kind (Doc.Root) = D.Object_Value);
      Require (Number (Doc, Doc.Root, "schema_version") = 1);
   end Parse;

   procedure Check_Unique (Values : Project_Vectors.Vector; Id : Natural; Path : String) is
   begin
      for Value of Values loop
         Require (Value.Quality_Project_Id /= Id and then To_String (Value.Canonical_Path) /= Path);
      end loop;
   end Check_Unique;

   procedure Read_Inventory is
      Rows, Page : D.Node;
   begin
      List_Projects (Item, Response);
      Result := Response.Status;
      if Result.Kind /= Success then return; end if;
      Parse (To_String (Response.Document), Inventory);
      Require (Text (Inventory, Inventory.Root, "kind") = "project-list");
      Rows := Member (Inventory, Inventory.Root, "projects", D.Array_Value);
      Require (Inventory.Length (Rows) <= 100_000);
      Page := Member (Inventory, Inventory.Root, "page", D.Object_Value);
      Require (Number (Inventory, Page, "offset") = 0
               and then Number (Inventory, Page, "total") = Inventory.Length (Rows)
               and then Number (Inventory, Page, "limit") >= Inventory.Length (Rows));
      Inventory_JSON := Response.Document;
      for Index in 1 .. Inventory.Length (Rows) loop
         declare
            Row : constant D.Node := Inventory.Element (Rows, Index);
            Id : constant Natural := Number (Inventory, Row, "id");
            Path : constant String := Text (Inventory, Row, "path");
            Enabled : constant Boolean := Inventory.As_Boolean (Member (Inventory, Row, "enabled", D.Boolean_Value));
            Removed : constant Boolean := Inventory.As_Boolean (Member (Inventory, Row, "removed", D.Boolean_Value));
            Key : Quality_Manager.Identities.Project_Key;
         begin
            Require (Id > 0 and then Path'Length > 0 and then Path (Path'First) = '/');
            Check_Unique (Registered, Id, Path);
            Key := (Identity, Positive (Id), To_Unbounded_String (Path));
            Registered.Append (Key);
            if Enabled and then not Removed then Eligible.Append (Key); end if;
         end;
      end loop;
   end Read_Inventory;

   procedure Match_Discovery is
      Rows : D.Node;
      Matched, Referenced : Project_Vectors.Vector;
   begin
      Parse (To_String (Response.Document), Discovery);
      Require (Text (Discovery, Discovery.Root, "kind") = "project-discovery");
      Rows := Member (Discovery, Discovery.Root, "projects", D.Array_Value);
      Require (Discovery.Length (Rows) <= 100_000);
      for Index in 1 .. Discovery.Length (Rows) loop
         declare
            Row : constant D.Node := Discovery.Element (Rows, Index);
            Id : constant Natural := Number (Discovery, Row, "project_id");
            Path : constant String := Text (Discovery, Row, "path");
            State : constant String := Text (Discovery, Row, "status");
            Found : Boolean := False;
         begin
            Require (Path'Length > 0 and then Path (Path'First) = '/');
            for Prior of Seen loop Require (To_String (Prior.Canonical_Path) /= Path); end loop;
            Seen.Append (Quality_Manager.Identities.Project_Key'(Identity, 1, To_Unbounded_String (Path)));
            --  Unregistered discoveries never become eligible or create a second registry.
            if State = "found" then
               Require (Id = 0);

            else
               Require (State in "registered" | "missing" and then Id > 0);
               Check_Unique (Referenced, Id, Path);
               for Key of Registered loop
                  if Key.Quality_Project_Id = Id then
                     Require (To_String (Key.Canonical_Path) = Path);
                     Found := True;
                     Referenced.Append (Key);
                     if State = "registered" then Matched.Append (Key); end if;
                  end if;
               end loop;
               Require (Found);
            end if;
         end;
      end loop;
      for Key of Eligible loop
         for Found of Matched loop
            if Quality_Manager.Identities.Equal (Key, Found) then Projects.Append (Key); end if;
         end loop;
      end loop;
   end Match_Discovery;
begin
   Projects.Clear;
   Result := Make_Result
     (Invalid_Request, "explicit discovery root and expected UUID are required", "qm.discovery.input");
   if Root = "" or else Expected_Database_Identity = "" then return; end if;
   Resolve_Database_Identity (Item, Identity, Result);
   if Result.Kind /= Success then return; end if;
   if To_String (Identity) /= Expected_Database_Identity then
      Result := Make_Result (Incompatible_Contract, "discovery database identity changed", "qm.discovery.identity");
      return;
   end if;
   Read_Inventory;
   if Result.Kind /= Success then return; end if;
   Args := [To_Unbounded_String ("project"), To_Unbounded_String ("discover"), To_Unbounded_String (Root),
            To_Unbounded_String ("--read-only"), To_Unbounded_String ("--format"), To_Unbounded_String ("json")];
   Invoke (Item, Args, Response, "project-discovery");
   Result := Response.Status;
   if Result.Kind /= Success then return; end if;
   Match_Discovery;
   Resolve_Database_Identity (Item, Final_Identity, Result);
   if Result.Kind /= Success then Projects.Clear; return; end if;
   Require (Final_Identity = Identity);
   List_Projects (Item, Response);
   Result := Response.Status;
   if Result.Kind /= Success then Projects.Clear; return; end if;
   Require (Response.Document = Inventory_JSON);
   Result := Make_Result (Success);
exception
   when Invalid =>
      Projects.Clear;
      Result := Make_Result
        (Incompatible_Contract, "authoritative discovery evidence is incomplete or inconsistent",
         "qm.discovery.contract");
end Discover_Eligible;
