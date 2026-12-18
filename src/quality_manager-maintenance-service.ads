--  Consume one independently authorized job per supervised timer invocation.
package Quality_Manager.Maintenance.Service is
   procedure Tick
     (Config_Path, Evidence_Path, Policy_Path, Pin : String; Result : out Results.Operation_Result);
   --  Pin binds configuration, inspection evidence and operator policy in that order.
   --  Only an empty queue is idle. Invalid or incomplete inputs fail closed.
end Quality_Manager.Maintenance.Service;
