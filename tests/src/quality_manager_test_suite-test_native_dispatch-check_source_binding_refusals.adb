separate (Quality_Manager_Test_Suite.Test_Native_Dispatch)
procedure Check_Source_Binding_Refusals is
begin
   for Case_Id in 1 .. 3 loop
      declare
         Name : constant String := "bound-native-drift-" & Positive'Image (Case_Id);
         Work : Quality_Manager.Storage.Schema.Work_Item :=
           Boundary_Work (Name, Quality_Manager.Model.Published, "candidate-source");
         Bound : Quality_Manager.Source_Bindings.Binding;
         Published : constant Quality_Manager.Storage.Schema.Dispatch := Boundary_Mapping (Name, "work:" & Name);
         Retained_Work : Quality_Manager.Storage.Schema.Work_Item;
      begin
         Quality_Manager.Source_Bindings.Decode (To_String (Work.Owner_Source_Binding), Bound, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "valid drift fixture binding");
         case Case_Id is
            when 1 => Bound.Native_Project := To_Unbounded_String ("substituted-project");
            when 2 => Bound.Native_Policy := To_Unbounded_String ("substituted-policy");
            when 3 => null;
         end case;
         Work.Owner_Source_Binding :=
           (if Case_Id = 3 then Null_Unbounded_String else
            To_Unbounded_String (Quality_Manager.Source_Bindings.Encode (Bound)));
         Quality_Manager.Storage.Records.Save (Store, Work, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "drift fixture persisted");
         Quality_Manager.Storage.Records.Save (Store, Published, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success, "drift mapping persisted");
         Quality_Manager.Dispatch.Queue_Persisted (Store, Runner, To_String (Work.Work_Id), Result);
         Assert (Result.Kind = (if Case_Id = 1 then Quality_Manager.Results.Integrity_Error
                                else Quality_Manager.Results.Stale_Evidence),
                 "native project, policy, and missing legacy binding refuse before queueing");
         Quality_Manager.Storage.Decoding.Read_Work (Store, To_String (Work.Work_Id), Retained_Work, Result);
         Assert (Result.Kind = Quality_Manager.Results.Success and then
                 Retained_Work.State = Quality_Manager.Model.Published,
                 "source binding refusal preserves published work");
      end;
   end loop;
end Check_Source_Binding_Refusals;
