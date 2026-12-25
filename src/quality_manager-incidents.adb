with GNAT.SHA256;
with Quality_Manager.Frames;
with Quality_Manager.Production;

package body Quality_Manager.Incidents is
   use Ada.Strings.Unbounded;
   use type Seconds;
   function Identity (Fields : String) return String is (GNAT.SHA256.Digest (Fields));

   function Classify
     (Result : Integrations.Processes.Execution_Result;
      Observed : Integrations.Observations.Outcome) return Cause
   is
      use Integrations.Observations;
      function Has (Fragment : String) return Boolean is (Index (Result.Error_Output, Fragment) > 0);
   begin
      case Observed is
         when Workspace_Busy => return Resource_Wait;
         when Invalid_Measurement | Missing_Measurement => return Measurement_Failure;
         when Command_Failed =>
            --  Inventory failures belong to the measurement producer. A
            --  complexity finding elsewhere cannot repair missing gcov notes.
            if Has ("raised PROGRAM_ERROR : missing coverage object ")
              or else Has ("raised PROGRAM_ERROR : ambiguous notes for ")
              or else Has ("raised PROGRAM_ERROR : incomplete coverage for ")
            then
               return Measurement_Failure;
            elsif Has ("entity key already has different content") then return Storage_Conflict;
            elsif Has ("waiting for current source assessment") then return Missing_Assessment;
            elsif Has ("FAIL ") or else Has ("coverage test failed") then return Prerequisite_Test;
            elsif Has ("compilation failed") or else Has ("gprbuild:") then return Build_Failure;
            else return Unknown;
            end if;
         when Completed => raise Invalid;
         when others => return Process_Failure;
      end case;
   end Classify;

   function Next_Action (Item : Incident) return Routing is
   begin
      case Item.Reason is
         when Resource_Wait => return Await_Resource;
         when Missing_Assessment => return Reassess;
         when Storage_Conflict | Health_Refusal | Pending_Notifications => return Reconcile;
         when Measurement_Failure => return Remeasure;
         when others => return (if Item.Occurrences = 1 then Reproduce else Investigate);
      end case;
   end Next_Action;

   function Due (Item : Incident; Parent, Inputs : String; Now : Seconds) return Boolean is
     (Item.Occurrences = 0 or else Item.Parent /= Parent or else Item.Inputs /= Inputs
      or else Now < Item.Latest or else Now >= Item.Next_Check);

   function Valid (Item : Incident) return Boolean is
     (Production.Hex (To_String (Item.Parent)) and then Production.Hex (To_String (Item.Inputs))
      and then Production.Hex (To_String (Item.Evidence))
      and then (Item.Previous = "" or else Production.Hex (To_String (Item.Previous)))
      and then Item.Occurrences > 0 and then Item.First > 0 and then Item.Latest >= Item.First
      and then Item.Next_Check >= Item.Latest and then Item.Next_Check - Item.Latest <= 86_400);

   function Observe
     (Prior : Incident; Parent, Inputs, Evidence : String; Step : Stage; Reason : Cause;
      Now : Seconds) return Incident
   is
      Item : Incident := (To_Unbounded_String (Parent), To_Unbounded_String (Inputs),
                           To_Unbounded_String (Evidence), Null_Unbounded_String,
                           Step, Reason, Now, Now, Now, 1);
      Wait : Seconds;
   begin
      if Prior.Occurrences > 0 then
         Item.Previous := To_Unbounded_String (Identity (Encode (Prior)));
         if Prior.Parent = Parent and then Prior.Inputs = Inputs and then Prior.Reason = Reason
           and then Prior.Step = Step and then Prior.Latest <= Now
         then
            Item.First := Prior.First;
            Item.Occurrences := Prior.Occurrences + 1;
         end if;
      end if;
      --  A busy shared workspace is not an unsuccessful remediation attempt.
      Wait := (if Reason = Resource_Wait then 0
               elsif Reason in Prerequisite_Test | Build_Failure and then Item.Occurrences >= 2 then 86_400
               else Seconds'Min (3_600, 60 * 2 ** Natural'Min (6, Item.Occurrences - 1)));
      Item.Next_Check := Now + Wait;
      if not Valid (Item) then raise Invalid; end if;
      return Item;
   end Observe;

   function Encode (Item : Incident) return String is
      Bytes : Text;
      procedure Add (Value : String) is
      begin
         Frames.Put (Bytes, Value);
      end Add;
   begin
      if not Valid (Item) then raise Invalid; end if;
      Add ("incident-v1");
      Add (To_String (Item.Parent));
      Add (To_String (Item.Inputs));
      Add (To_String (Item.Evidence));
      Add (To_String (Item.Previous));
      Add (Item.Step'Image);
      Add (Item.Reason'Image);
      Add (Item.First'Image);
      Add (Item.Latest'Image);
      Add (Item.Next_Check'Image);
      Add (Item.Occurrences'Image);
      return To_String (Bytes);
   end Encode;

   function Decode (Data : String) return Incident is
      Pos : Positive := Data'First;
      Item : Incident;
      function Take return String is (Frames.Take (Data, Pos));
   begin
      if Data'Length > 1_024 or else Take /= "incident-v1" then raise Invalid; end if;
      Item.Parent := To_Unbounded_String (Take);
      Item.Inputs := To_Unbounded_String (Take);
      Item.Evidence := To_Unbounded_String (Take);
      Item.Previous := To_Unbounded_String (Take);
      Item.Step := Stage'Value (Take);
      Item.Reason := Cause'Value (Take);
      Item.First := Seconds'Value (Take);
      Item.Latest := Seconds'Value (Take);
      Item.Next_Check := Seconds'Value (Take);
      Item.Occurrences := Natural'Value (Take);
      if Encode (Item) /= Data then raise Invalid; end if;
      return Item;
   exception
      when Frames.Invalid | Constraint_Error => raise Invalid;
   end Decode;
end Quality_Manager.Incidents;
