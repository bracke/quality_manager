with Ada.Strings.Unbounded;
with Quality_Manager.Results;

--  Explicit independent-store service launched by the pinned native verifier contract, with an empty environment.
package Quality_Manager.Integration_Authority is
   --  Independent command service for exact durable coordinator authorization; never opens native storage.
   procedure Run
     (Database_Path, Request_Path : String; Reply : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Read a bounded native request and atomically authorize only exact already retained coordinator evidence.
   --  @param Database_Path Existing absolute independent coordinator database; never created or implicitly migrated.
   --  @param Request_Path Existing absolute native request file; symlink paths and overlong documents are refused.
   --  @param Reply Original qualified-integration-authorization-v1 on success, empty on failure.
   --  @param Result No native store is opened, upstream owner invoked, or external source written.
   procedure Run_Recovery
     (Database_Path, Request_Path : String; Reply : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Independently authorize exact prepared recovery through its separate domain and larger bounded request.
   --  @param Database_Path Existing absolute independent coordinator database; never created or implicitly migrated.
   --  @param Request_Path Existing absolute unlinked recovery request file; limited to 524,288 bytes.
   --  @param Reply Original qualified-recovery-authorization-v1 on success, empty on failure.
   --  @param Result No native store is opened, upstream owner invoked, or external source written.
end Quality_Manager.Integration_Authority;
