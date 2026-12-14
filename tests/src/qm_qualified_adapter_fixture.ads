with Ada.Strings.Unbounded;
with Interfaces;
with Quality_Manager.Candidates;
with Quality_Manager.Integration_Contexts;
with Quality_Manager.Protection;
with Quality_Manager.Results;
with Quality_Manager.Storage;

--  Explicitly simulated upstream producers for existing coordinator component tests, never production evidence.
package QM_Qualified_Adapter_Fixture is
   procedure Qualify
     (Store : in out Quality_Manager.Storage.Store; Value : in out Quality_Manager.Candidates.Evidence;
      Owner : Ada.Strings.Unbounded.Unbounded_String; Fence, Now : Interfaces.Unsigned_64;
      Context : out Quality_Manager.Integration_Contexts.Context;
      Result : out Quality_Manager.Results.Operation_Result;
      Original, Proposed : Quality_Manager.Protection.Inventory := (others => <>));
   procedure Prepare
     (Store : in out Quality_Manager.Storage.Store; Context : Quality_Manager.Integration_Contexts.Context;
      Now : Interfaces.Unsigned_64; Result : out Quality_Manager.Results.Operation_Result);
   procedure Handle (Done : out Boolean);
end QM_Qualified_Adapter_Fixture;
