with Ada.Strings.Unbounded;
with Quality_Manager.CLI;
with Quality_Manager.Results;

--  Bounded inbox inspection and evidence-bound acknowledgement.
package Quality_Manager.Notification_Commands is
   procedure Run
     (Arguments : CLI.Argument_Vectors.Vector; Reply : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Results.Operation_Result);
   --  @param Arguments Complete command including notifications.
   --  @param Reply JSON or help on success, empty on failure.
   --  @param Result No command grants remediation authority.
end Quality_Manager.Notification_Commands;
