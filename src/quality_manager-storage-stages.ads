with Quality_Manager.Production;

--  Atomic storage of evidence for a single frozen production qualification run.
package Quality_Manager.Storage.Stages is
   type Step is (Baseline, Supervised, Authorized, Operation, Recovery, Corrections, Decision);
   Maximum_Evidence : constant := 65_536;
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   type Receipt is record
      Previous, Digest, Evidence_SHA256, Evidence : Text;
   end record;
   --  @field Previous Contract fingerprint at baseline, otherwise the preceding receipt digest.
   --  @field Digest SHA-256 of the entire versioned record.
   --  @field Evidence_SHA256 SHA-256 of the original evidence bytes.
   --  @field Evidence Exact embedded evidence, never interpreted as an authorization.

   procedure Resolve
     (Item : in out Store; Contract : Production.Binding; Run : String; Phase : Step;
      Value : out Receipt; Result : out Results.Operation_Result);
   --  Reconstruct and validate every predecessor through the requested stage.

   procedure Append
     (Item : in out Store; Contract : Production.Binding; Run : String; Phase : Step;
      Previous, Evidence, Evidence_SHA256 : String; Value : out Receipt; Result : out Results.Operation_Result);
   --  Save a bounded immutable stage or verify byte-identical replay.
   --  Callers must independently authenticate the embedded evidence before credit.
end Quality_Manager.Storage.Stages;
