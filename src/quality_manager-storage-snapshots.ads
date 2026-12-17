with Ada.Finalization;

--  Producer-owned quiescence over existing coordinator state.
package Quality_Manager.Storage.Snapshots is
   --  Retain the coordinator database's actual shared process lock without changing owner state.
   Contract_Version : constant Positive := 1;
   --  Version of the coordinator state snapshot contract.

   Refused : exception;
   --  Existing identity, schema, complete journal evidence or external-work quiescence cannot be established.

   type Guard is new Ada.Finalization.Limited_Controlled with private;
   --  Noncopyable scope-bound coordinator read-only hold.

   function Hold
     (Path, Expected_Identity : String; Maximum_Journals : Positive := 100_000) return Guard;
   --  Hold existing state without initialization, migration, recovery or external invocation.
   --  @param Path Existing coordinator database.
   --  @param Expected_Identity Exact previously discovered persistent installation identity; empty is refused.
   --  @param Maximum_Journals Complete journal scan bound; exhaustion refuses rather than truncating evidence.
   --  @return Owner hold excluding writable opens until explicit release or finalization.
   --  @exception Refused Unknown identity/schema, busy state, incomplete scan or unresolved external operation.

   function Ready (Item : Guard) return Boolean;
   --  Inspect the validated lifetime of the coordinator hold.
   --  @param Item Owner guard.
   --  @return True only while its validated read-only database remains open.

   function Identity (Item : Guard) return String;
   --  Inspect the persistent installation identity.
   --  @param Item Owner guard.
   --  @return Owner identity while ready, otherwise empty.

   function Schema_Version (Item : Guard) return Natural;
   --  Inspect the supported coordinator schema version.
   --  @param Item Owner guard.
   --  @return Owner schema while ready, otherwise zero.

   function Generation (Item : Guard) return Natural;
   --  Inspect the observed database commit generation under the retained hold.
   --  @param Item Owner guard.
   --  @return Owner commit generation while ready, otherwise zero.

   function Snapshot_Identity (Item : Guard) return String;
   --  Inspect the opaque installation identity and observed generation; this is not a content digest.
   --  @param Item Owner guard.
   --  @return Owner snapshot identity while ready, otherwise empty.

   function Location (Item : Guard) return String;
   --  Inspect the absolute carrier path bound to the hold.
   --  @param Item Owner guard.
   --  @return Absolute database path while ready, otherwise empty.

   procedure Release (Item : in out Guard);
   --  Release idempotently without reconciling, completing or discarding operation evidence.
   --  @param Item Owner guard to release.

private
   type Guard is new Ada.Finalization.Limited_Controlled with record
      Holder : Store;
      Valid : Boolean := False;
   end record;
   overriding procedure Finalize (Item : in out Guard);
   --  Release the process hold during scope exit and acquisition unwinding.
   --  @param Item Guard being finalized.
end Quality_Manager.Storage.Snapshots;
