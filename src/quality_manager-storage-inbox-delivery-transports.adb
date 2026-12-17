with Ada.Calendar;
with Ada.Calendar.Conversions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Quality_Manager.Identities; use Quality_Manager.Identities;
with Quality_Manager.Integrations.Processes;

package body Quality_Manager.Storage.Inbox.Delivery.Transports is
   use Results;
   use type Config.Notification_Transport;
   package P renames Integrations.Processes;

   function Now return Timestamp is
     (Timestamp (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));

   procedure Dispatch
     (Item : in out Store; Options : Config.Production_Options; Id : String; Target : Route;
      Authorized : not null access function
        (Reference, Deployment, Coordinator, Occurrence, Evidence : String; Target : Route) return Boolean;
      Result : out Operation_Result) is
      Value : Message;
      Attempt : Ticket;
      Request : P.Request;
      Response : P.Execution_Result;
      Coordinator : constant String := Identity (Item);
      Reference : constant String := To_String (Options.Transport_Authority_Reference);
      Deployment : constant String := To_String (Options.Deployment_Identity);
      Destination : constant String := To_String (Target.Destination);
      function Permitted return Boolean is
        (Authorized (Reference, Deployment, Coordinator, Id, Value.Notice.Evidence_Id, Target));
      procedure Add (Argument : String) is
      begin
         Request.Arguments.Append (To_Unbounded_String (Argument));
      end Add;
   begin
      if not Options.Validated or else Options.Transport /= Config.External
        or else Reference = "" or else Deployment = "" or else Coordinator = ""
        or else Length (Target.Driver) not in 2 .. 4_096 or else Element (Target.Driver, 1) /= '/'
        or else Index (Target.Driver, String'(1 => ASCII.NUL)) /= 0
        or else Destination'Length not in 1 .. 128
        or else (for some C of Destination => C not in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.')
      then
         Result := Make_Result (Authorization_Required, "external transport is not configured");
         return;
      end if;
      Inspect (Item, Id, Value, Result);
      if Result.Kind /= Success then return; end if;
      if not Permitted then
         Result := Make_Result (Authorization_Required, "notification route denied");
         return;
      end if;
      Claim (Item, Id, Target.Via, Now, Attempt, Result);
      if Result.Kind /= Success then return; end if;
      declare
         Binding : constant String := Canonical_Digest
           ([Text_Value ("notify-v1"), Text_Value (Attempt.Binding), Text_Value (Deployment),
             Text_Value (Reference), Text_Value (To_String (Target.Driver)), Text_Value (Destination)]);
         Prefix : constant String := "notify-v1 " & Target.Via'Image & " " & Binding & " ";
         Accepted : constant String := Prefix & "delivered" & ASCII.LF;
         Rejected : constant String := Prefix & "rejected" & ASCII.LF;
      begin
         Request.Executable := Target.Driver;
         Request.Working_Directory := To_Unbounded_String ("/");
         Request.Timeout_Seconds := 5;
         Request.Output_Limit := 1_024;
         Add ("notify-v1");
         Add (Target.Via'Image);
         Add (Destination);
         Add (Binding);
         Add (Id);
         Add (Value.Notice.Priority'Image);
         Add (Value.Notice.Kind'Image);
         if not Permitted then
            Finish (Item, Attempt, False, Now, "authority revoked:" & Binding, Result);
            if Result.Kind = Success then Result := Make_Result (Authorization_Required, "authority revoked"); end if;
            return;
         end if;
         P.Execute (Request, Response);
         if not Response.Started then
            Finish (Item, Attempt, False, Now, "not started:" & Binding, Result);
         elsif Response.Timed_Out or else Response.Cancelled or else Response.Output_Exceeded
           or else Response.Exit_Status /= 0 or else Length (Response.Error_Output) /= 0
           or else (Response.Standard_Output /= Accepted and then Response.Standard_Output /= Rejected)
         then
            Result := Make_Result (Interrupted, "unconfirmed transport outcome requires reconciliation");
            return;
         else
            Finish (Item, Attempt, Response.Standard_Output = Accepted, Now,
                    To_String (Response.Standard_Output), Result);
            if Response.Standard_Output = Accepted then return; end if;
         end if;
         if Result.Kind = Success then
            Result := Make_Result (Temporarily_Unavailable, "transport did not deliver");
         end if;
      end;
   exception
      when others =>  --  AQ: audited exception boundary
         Result := Make_Result (Execution_Error, "optional transport failed");
   end Dispatch;
end Quality_Manager.Storage.Inbox.Delivery.Transports;
