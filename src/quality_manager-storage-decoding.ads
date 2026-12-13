with Interfaces;
with Quality_Manager.Results;
with Quality_Manager.Storage.Schema;

--  Decodes typed records from persistent entities.
package Quality_Manager.Storage.Decoding is
   --  Decodes typed snapshots without granting authority or opening nested transactions.
   procedure Decode_Approval
     (Stored : Quality_Manager.Storage.Stored_Entity;
      Value  : out Quality_Manager.Storage.Schema.Approval;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Decode a durable approval without granting authority or opening a transaction.
   --  @param Stored Exact persisted approval row.
   --  @param Value Typed approval; callers must check Result before use.
   --  @param Result Normalized decode result.

   procedure Decode_Verification
     (Stored : Quality_Manager.Storage.Stored_Entity;
      Value : out Quality_Manager.Storage.Schema.Verification;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Decode one exact immutable independent verification row without inferring that its gates passed.
   --  @param Stored Exact persisted verification row.
   --  @param Value Complete typed evidence on success, empty on failure.
   --  @param Result Header, shape and field integrity only; failure and subject checks remain mandatory.

   procedure Decode_Work
     (Stored : Quality_Manager.Storage.Stored_Entity;
      Value  : out Quality_Manager.Storage.Schema.Work_Item;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Decode a work snapshot without opening a transaction.
   --  @param Stored Exact persisted snapshot.
   --  @param Value Typed work, empty on failure.
   --  @param Result Normalized decode result.

   procedure Read_Work
     (Item    : in out Quality_Manager.Storage.Store;
      Work_Id : String;
      Value   : out Quality_Manager.Storage.Schema.Work_Item;
      Result  : out Quality_Manager.Results.Operation_Result);
   --  Perform Read Work.
   --  @param Item Item.
   --  @param Work_Id Work Id.
   --  @param Value Value.
   --  @param Result Result.

   procedure Read_Active_Dispatch
     (Item                : in out Quality_Manager.Storage.Store;
      Logical_Remediation : String;
      Value               : out Quality_Manager.Storage.Schema.Dispatch;
      Result              : out Quality_Manager.Results.Operation_Result);
   --  Perform Read Active Dispatch.
   --  @param Item Item.
   --  @param Logical_Remediation Logical Remediation.
   --  @param Value Value.
   --  @param Result Result.

   procedure Decode_Active_Dispatch
     (Stored : Quality_Manager.Storage.Stored_Entity;
      Logical_Remediation : String;
      Value : out Quality_Manager.Storage.Schema.Dispatch;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Decode an active dispatch snapshot without opening a transaction.
   --  @param Stored Exact persisted snapshot.
   --  @param Logical_Remediation Owning remediation identity.
   --  @param Value Typed active dispatch.
   --  @param Result Normalized decode result.

   procedure Find_Approval_For_Work
     (Item   : in out Quality_Manager.Storage.Store;
      Work   : Quality_Manager.Storage.Schema.Work_Item;
      Now    : Interfaces.Unsigned_64;
      Value  : out Quality_Manager.Storage.Schema.Approval;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Perform Find Approval For Work.
   --  @param Item Item.
   --  @param Work Work.
   --  @param Now Now.
   --  @param Value Value.
   --  @param Result Result.
end Quality_Manager.Storage.Decoding;
