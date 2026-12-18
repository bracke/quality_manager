with GNAT.SHA256;
with Quality_Manager.Campaigns;
with Quality_Manager.Releases;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;

package body Quality_Manager.Production.Workflows is
   use Ada.Strings.Unbounded;
   use Results;
   use type Scheduler.Store_Access;

   procedure Observe
     (Database : Scheduler.Store_Access; Evidence : Maintenance.Evidence_Identity;
      Remediation, Release_Id : String; Next : out Action; Reference : out Text;
      Result : out Operation_Result) is
      Current : aliased constant Maintenance.Evidence_Identity := Evidence;
      Campaign : Campaigns.Context;
      Release : Releases.Context;
      Work : Storage.Schema.Work_Item;
      Shared, Bundle : Text;
      Found : Boolean;
   begin
      Next := Hold;
      Reference := Null_Unbounded_String;
      if Database = null or else (Remediation'Length = 0) = (Release_Id'Length = 0) then
         Result := Make_Result (Invalid_Request);
         return;
      elsif Maintenance.Assessment_Due (Evidence) or else Length (Evidence.Current_Source) = 0
        or else Length (Evidence.Current_Policy) = 0 or else Length (Evidence.Current_Toolchain) = 0
      then
         Next := Refresh_Assessment;
         Result := Make_Result (Stale_Evidence);
         return;
      end if;
      if Release_Id'Length > 0 then
         Releases.Initialize (Release, Database);
         Releases.Read_Evidence (Release, Release_Id, Current'Access, Bundle, Result);
         if Result.Kind = Success then
            Next := Review_Evidence;
            Reference := To_Unbounded_String (GNAT.SHA256.Digest (To_String (Bundle)));
         end if;
         return;
      end if;
      Campaigns.Initialize (Campaign, Database);
      Campaigns.Find_Shared_Work (Campaign, Remediation, Shared, Found, Result);
      if Result.Kind /= Success then return; end if;
      if Found then
         Storage.Decoding.Read_Work (Database.all, To_String (Shared), Work, Result);
         if Result.Kind /= Success then return; end if;
         if Work.Work_Id /= Shared or else Work.Global_Remediation /= Remediation then
            Result := Make_Result (Integrity_Error);
            return;
         end if;
         Next := Follow_Work;
         Reference := Shared;
      else
         Next := Await_Campaign;
         Result := Make_Result (Not_Ready);
      end if;
   end Observe;
end Quality_Manager.Production.Workflows;
