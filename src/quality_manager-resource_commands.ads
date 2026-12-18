with Ada.Strings.Unbounded;
with Quality_Manager.CLI;
with Quality_Manager.Results;

--  Read-only capacity decision inspection.
package Quality_Manager.Resource_Commands is
   procedure Run
     (Arguments : CLI.Argument_Vectors.Vector; Reply : out Ada.Strings.Unbounded.Unbounded_String;
      Result : out Results.Operation_Result);
   --  @param Arguments Complete command including resources.
   --  @param Reply JSON or help on success, empty on failure.
   --  @param Result No command grants remediation authority.
end Quality_Manager.Resource_Commands;
