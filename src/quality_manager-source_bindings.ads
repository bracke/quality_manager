with Ada.Strings.Unbounded;
with Jsonlib.Documents;
with Quality_Manager.Results;

--  Preserve distinct source-owner identities from an authenticated Improve plan.
package Quality_Manager.Source_Bindings is
   --  Versioned independent source-owner identities for coordinated execution.
   Contract : constant String := "planned-source-binding-v1";
   --  Supported owner source-binding contract.
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   --  Opaque owner identity.
   type Binding is record
      Assessment_Source, Working_Source, Native_Source, Native_Project, Native_Policy : Text;
   end record;
   --  Source identities retain their owner's algorithms and native ownership.
   --  @field Assessment_Source AQ registered baseline source.
   --  @field Working_Source Improve's working-tree source.
   --  @field Native_Source Native execution source under configured repository roots.
   --  @field Native_Project Native project identity.
   --  @field Native_Policy Native execution configuration identity.

   procedure Read
     (Document : Jsonlib.Documents.Document;
      Node : Jsonlib.Documents.Node;
      Value : out Binding;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Validate the exact closed owner object without comparing different source domains.
   --  @param Document Already parsed owner response with duplicate keys refused.
   --  @param Node Exact source-binding object.
   --  @param Value Validated separate identities, empty on failure.
   --  @param Result Normalized compatibility result.
   procedure Decode
     (Payload : String; Value : out Binding; Result : out Quality_Manager.Results.Operation_Result);
   --  Read a bounded retained binding; missing legacy evidence never supplies a native identity.
   --  @param Payload Retained versioned owner binding.
   --  @param Value Separate validated identities.
   --  @param Result Missing, malformed or successful evidence.
   procedure Check_Native
     (Value : Binding;
      Assessment_Source, Native_Source, Native_Project, Native_Policy : String;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Match each current native identity to the same role in the frozen owner binding.
   --  @param Value Validated frozen owner binding.
   --  @param Assessment_Source AQ baseline retained in the immutable work.
   --  @param Native_Source Independently inspected native source.
   --  @param Native_Project Independently inspected native project identity.
   --  @param Native_Policy Independently inspected native execution policy.
   --  @param Result Missing, mismatched, stale or successful native ownership.
   Findings_Marker : constant String := "__source_binding_v1__";
   --  Work payload marker for finding identities retained with the immutable owner binding.
   function Retained (Value : Binding; Findings : String) return String;
   --  Retain complete owner identities and the exact finding set outside the fixed-size work row.
   --  @param Value Validated owner binding.
   --  @param Findings Exact canonical finding identities.
   --  @return Versioned immutable evidence JSON.
   procedure Read_Retained
     (Payload : String; Value : out Binding; Findings : out Text;
      Result : out Quality_Manager.Results.Operation_Result);
   --  Validate complete retained evidence without deriving or replacing an owner identity.
   --  @param Payload Exact immutable evidence JSON.
   --  @param Value Complete validated binding.
   --  @param Findings Exact retained finding identities.
   --  @param Result Compatibility or integrity result.
   function Reference (Payload : String) return String;
   --  Compute the immutable content address of a validated canonical binding.
   --  @param Payload Canonical retained owner and finding evidence JSON.
   --  @return Domain-separated SHA-256 reference.
   function Encode (Value : Binding) return String;
   --  Retain the complete owner binding with canonical JSON escaping.
   --  @param Value Complete validated binding.
   --  @return Stable bounded-format JSON.
end Quality_Manager.Source_Bindings;
