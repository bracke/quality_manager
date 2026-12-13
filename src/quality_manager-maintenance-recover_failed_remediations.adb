with Quality_Manager.Recovery_Contexts;

separate (Quality_Manager.Maintenance)
procedure Recover_Failed_Remediations
  (Item : in out Context; Project_Selector : String; Now : Interfaces.Unsigned_64; Result : out Operation_Result) is
   Values : Quality_Manager.Storage.Entity_Vectors.Vector;
   Work : Quality_Manager.Storage.Schema.Work_Item;
   Payload : Unbounded_String;
   Recovery_Context : Quality_Manager.Recovery_Contexts.Context;
   Outcome : Quality_Manager.Integrations.Runner.Recovery_Outcome;
   Local : Operation_Result;
begin
   Quality_Manager.Storage.List
     (Item.Database.all, Quality_Manager.Storage.Work_Item_Record, Values, 100_000, Result);
   if Result.Kind /= Success then return; end if;
   for Stored of Values loop
      if To_String (Stored.State) = Quality_Manager.Model.Integration_Recovery'Image then
         Renew_Coordinator_Lease (Item, Result);
         if Result.Kind /= Success then return; end if;
         Quality_Manager.Storage.Decoding.Decode_Work (Stored, Work, Result);
         if Result.Kind /= Success then return; end if;
         if Selected (Project_Selector, Work.Project.Quality_Project_Id, To_String (Work.Project.Canonical_Path)) then
            Quality_Manager.Storage.Read_Work_Recovery_Context
              (Item.Database.all, To_String (Work.Work_Id), Payload, Local);
            if Local.Kind = Success then
               Quality_Manager.Recovery_Contexts.Decode (To_String (Payload), Recovery_Context, Result);
               if Result.Kind /= Success then return; end if;
               Quality_Manager.Dispatch.Recover_Qualified
                 (Item.Database.all, Item.Runner, Recovery_Context, Now, Outcome, Result);
               if Result.Kind not in Success | Negative_Result then return; end if;
               --  Every terminal native outcome leaves the remediation failed; no completion count changes here.
               Result := Make_Result (Success);
            elsif Local.Kind not in Not_Found | Not_Ready then
               Result := Local;
               return;
            end if;
         end if;
      end if;
   end loop;
   Result := Make_Result (Success);
end Recover_Failed_Remediations;
