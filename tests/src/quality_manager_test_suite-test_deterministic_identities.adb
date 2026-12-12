separate (Quality_Manager_Test_Suite)
procedure Test_Deterministic_Identities (Item : in out Fixture) is
   pragma Unreferenced (Item);
   Project : constant Quality_Manager.Identities.Project_Key :=
     (To_Unbounded_String ("database-a"), 7, To_Unbounded_String ("/project"));
   First : constant String := Quality_Manager.Identities.Work_Identity
     (Project, 3, "AQ-01" & ASCII.LF & "AQ-02", "maintenance:cycle-1");
   Again : constant String := Quality_Manager.Identities.Work_Identity
     (Project, 3, "AQ-01" & ASCII.LF & "AQ-02", "maintenance:cycle-1");
   Campaign : constant String := Quality_Manager.Identities.Work_Identity
     (Project, 3, "AQ-01" & ASCII.LF & "AQ-02", "campaign:coverage");
   Global : constant String := Quality_Manager.Identities.Global_Remediation_Identity
     (Project, 3, "AQ-01" & ASCII.LF & "AQ-02");
begin
   Assert (First'Length = 64, "SHA-256 identity uses 64 lowercase hex digits");
   Assert (First = Again, "logical identity is deterministic");
   Assert (First /= Campaign, "workflow objectives retain distinct identities");
   Assert (Global /= First and then Global /= Campaign, "global remediation identity is separately framed");
   Assert
     (Quality_Manager.Identities.Operation_Identity ("assessment", First) /= 0
      and then Quality_Manager.Identities.Operation_Identity ("assessment", First)
        = Quality_Manager.Identities.Operation_Identity ("assessment", First)
      and then Quality_Manager.Identities.Operation_Identity ("assessment", First)
        /= Quality_Manager.Identities.Operation_Identity ("publication", First),
      "operation identities are deterministic, nonzero, and purpose-qualified");
   Assert
     (Quality_Manager.Identities.Execution_Identity
        (Quality_Manager.Identities.Dispatch_Identity (First, "plan", 2, "task"), 1)
      /= Quality_Manager.Identities.Execution_Identity
        (Quality_Manager.Identities.Dispatch_Identity (First, "plan", 2, "task"), 2),
      "attempt number participates in execution identity");
   declare
      --  An independent SHA-256 engine receives explicitly encoded wire frames, crossing the streaming buffer.
      Payload : constant String (1 .. 4_096) := [others => 'x'];
      Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
      Text_Frame : constant String := ASCII.SOH & [1 .. 6 => ASCII.NUL] & ASCII.DLE & ASCII.NUL;
      Number_Frame : constant String := ASCII.STX & [1 .. 7 => ASCII.NUL] & ASCII.BS
        & [1 .. 7 => ASCII.NUL] & ASCII.SOH;
   begin
      GNAT.SHA256.Update (Hash, Text_Frame);
      GNAT.SHA256.Update (Hash, Payload);
      GNAT.SHA256.Update (Hash, Number_Frame);
      Assert (Quality_Manager.Identities.Canonical_Digest
                ([Quality_Manager.Identities.Text_Value (Payload), Quality_Manager.Identities.Number_Value (1)])
              = GNAT.SHA256.Digest (Hash),
              "streamed coordinator identity retains exact field-kind, length and big-endian number framing");
   end;
   Assert (Quality_Manager.Qualification.Policy_Binding ("quality-policy", "")
             = Quality_Manager.Qualification.Policy_Binding ("quality-policy"),
           "legacy work retains its original qualification policy domain");
   Assert (Quality_Manager.Qualification.Policy_Binding ("quality-policy", "protection-policy")
             /= Quality_Manager.Qualification.Policy_Binding ("protection-policy", "quality-policy"),
           "quality and permission identities remain separately ordered policy domains");
end Test_Deterministic_Identities;

