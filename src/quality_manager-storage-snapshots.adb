with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Database;
with Quality_Manager.Journal;
with Quality_Manager.Results;

package body Quality_Manager.Storage.Snapshots is
   package R renames Quality_Manager.Results;
   package J renames Quality_Manager.Journal;
   use type R.Result_Kind;

   function Journal_State (Value : String) return J.Journal_State is
   begin
      return J.Journal_State'Value (Value);
   exception
      when Constraint_Error => raise Refused with "unknown persisted coordinator operation state";
   end Journal_State;

   function Hold
     (Path, Expected_Identity : String; Maximum_Journals : Positive := 100_000) return Guard is
   begin
      if Path = "" or else Expected_Identity = "" then
         raise Refused with "coordinator snapshot requires existing state and exact installation identity";
      end if;
      return Item : Guard do
         declare
            Status : R.Operation_Result;
            Rows : Entity_Vectors.Vector;
         begin
            Storage.Open (Item.Holder, Path, False, Status, Require_Existing => True);
            if Status.Kind /= R.Success then raise Refused with R.Message (Status); end if;
            if Storage.Identity (Item.Holder) /= Expected_Identity then
               raise Refused with "coordinator installation identity does not match";
            end if;
            Storage.List (Item.Holder, Journal_Record, Rows, Maximum_Journals, Status);
            if Status.Kind /= R.Success then raise Refused with R.Message (Status); end if;
            for Row of Rows loop
               declare
                  State : constant J.Journal_State := Journal_State (Ada.Strings.Unbounded.To_String (Row.State));
               begin
                  if Row.Terminal /= J.Is_Terminal (State)
                    or else State in J.Invoking | J.Reconciling | J.Needs_Intervention
                  then
                     raise Refused with "coordinator external operation remains active or uncertain";
                  end if;
               end;
            end loop;
            Item.Valid := True;
         end;
      end return;
   end Hold;

   function Ready (Item : Guard) return Boolean is
     (Item.Valid and then Storage.Is_Open (Item.Holder) and then Database.Is_Open (Item.Holder.DB)
      and then Database.Is_Read_Only (Item.Holder.DB));
   function Identity (Item : Guard) return String is
     (if Ready (Item) then Storage.Identity (Item.Holder) else "");
   function Schema_Version (Item : Guard) return Natural is
     (if Ready (Item) then Current_Schema_Version else 0);
   function Generation (Item : Guard) return Natural is
     (if Ready (Item) then Database.Commit_Version (Item.Holder.DB) else 0);
   function Snapshot_Identity (Item : Guard) return String is
     (if Ready (Item) then "qm-state-v1:" & Identity (Item) & ":"
      & Ada.Strings.Fixed.Trim (Natural'Image (Generation (Item)), Ada.Strings.Both) else "");
   function Location (Item : Guard) return String is
     (if Ready (Item) then Storage.Location (Item.Holder) else "");

   procedure Release (Item : in out Guard) is
      Status : R.Operation_Result;
   begin
      Item.Valid := False;
      Storage.Close (Item.Holder, Status);
   end Release;

   overriding procedure Finalize (Item : in out Guard) is
   begin
      Release (Item);
   end Finalize;
end Quality_Manager.Storage.Snapshots;
