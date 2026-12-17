with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Jsonlib.Serializers;
with Quality_Manager.Storage.Inbox;

package body Quality_Manager.Notification_Commands is
   use Results;
   package B renames Storage.Inbox;

   procedure Run
     (Arguments : CLI.Argument_Vectors.Vector; Reply : out Unbounded_String; Result : out Operation_Result) is
      function Arg (N : Positive) return String is
        (if N <= Arguments.Last_Index then Arguments.Element (N) else "");
      Command : constant String := Arg (2);
      Count : constant Natural := Natural (Arguments.Length);
      DB : Storage.Store;
      Closed : Operation_Result;
      Ids : B.Identifiers.Vector;
      Data : Unbounded_String;
      Value : B.Message;
      Seen : Boolean;
      function Quote (Value : String) return String is ('"' & Jsonlib.Serializers.Escape (Value) & '"');

      procedure Describe (Id : String) is
      begin
         B.Inspect (DB, Id, Value, Result);
         if Result.Kind /= Success then return; end if;
         B.Acknowledged (DB, Id, Seen, Result);
         if Result.Kind /= Success then return; end if;
         Append (Data, "{""id"":" & Quote (Id) & ",""kind"":" & Quote (Value.Notice.Kind'Image)
                 & ",""severity"":" & Quote (Value.Notice.Priority'Image)
                 & ",""subject"":" & Quote (To_String (Value.Subject))
                 & ",""owner"":" & Quote (To_String (Value.Owner))
                 & ",""occurrence"":" & Quote (To_String (Value.Occurrence))
                 & ",""evidence_id"":" & Quote (Value.Notice.Evidence_Id)
                 & ",""acknowledged"":" & (if Seen then "true" else "false") & "}");
      end Describe;
   begin
      Reply := Null_Unbounded_String;
      if Arg (1) = "notifications" and then Command = "--help" and then Count = 2 then
         Reply := To_Unbounded_String
           ("notifications list --database PATH" & ASCII.LF
            & "notifications show --database PATH --id ID" & ASCII.LF
            & "notifications acknowledge --database PATH --id ID --evidence DIGEST");
         Result := Make_Result (Success);
         return;
      end if;
      if Arg (1) /= "notifications" or else Arg (3) /= "--database" or else Arg (4) = ""
        or else not ((Command = "list" and then Count = 4)
                     or else (Arg (5) = "--id" and then Arg (6)'Length = 64
                              and then ((Command = "show" and then Count = 6)
                                        or else (Command = "acknowledge" and then Count = 8
                                                 and then Arg (7) = "--evidence" and then Arg (8)'Length = 64))))
      then
         Result := Make_Result (Invalid_Request, "invalid notifications command, see notifications --help");
         return;
      end if;
      Storage.Open (DB, Arg (4), Command = "acknowledge", Result, Require_Existing => True);
      if Result.Kind /= Success then return; end if;
      Data := To_Unbounded_String ("{""schema_version"":1,""command"":" & Quote (Command) & ",""notifications"":[");
      if Command = "list" then
         B.Pending (DB, Ids, 1_000, Result);
         for Id of Ids loop
            if Id /= Ids.First_Element then Append (Data, ","); end if;
            Describe (Id);
            exit when Result.Kind /= Success;
         end loop;
      else
         if Command = "acknowledge" then B.Acknowledge (DB, Arg (6), Arg (8), Result); end if;
         if Result.Kind = Success then Describe (Arg (6)); end if;
      end if;
      Storage.Close (DB, Closed);
      if Result.Kind = Success then Result := Closed; end if;
      if Result.Kind = Success then Reply := Data & "]}"; end if;
   end Run;
end Quality_Manager.Notification_Commands;
