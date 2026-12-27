with Ada.Calendar.Conversions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Quality_Manager.Dispatch;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Results; use Quality_Manager.Results;

package body Quality_Manager.Storage.Corrections is
   package C renames Quality_Manager.Candidates;
   package Q renames Quality_Manager.Qualification;
   package M renames Quality_Manager.Model;
   package I renames Quality_Manager.Identities;
   package D renames Quality_Manager.Dispatch;
   subtype Seconds is Interfaces.Unsigned_64;
   use type Seconds, M.Work_State, Q.Gate_Kind;
   function T (Value : Unbounded_String) return String renames To_String;
   function Clock return Seconds is (Seconds (Ada.Calendar.Conversions.To_Unix_Time_64 (Ada.Calendar.Clock)));
   Token : aliased constant Correction_Permit := (Authorized => True);
   Prefix : constant String := "repair-v1:";
   function Pending (Fence : Candidate_Fence) return Boolean is
     (Ada.Strings.Fixed.Index (T (Fence.Cause), Prefix) = 1);

   Exhausted : constant String := "repair-exhausted:";
   function Compilation_Detail (Fence : Candidate_Fence; Value : C.Evidence) return String is
      Start : constant String := (if Pending (Fence) then Prefix else Exhausted) & Compilation'Image & ":";
      Cause : constant String := T (Fence.Cause);
   begin
      if Ada.Strings.Fixed.Index (Cause, Start) /= 1 then return ""; end if;
      return Compiler_Diagnostics.Read (Cause (Start'Length + 1 .. Cause'Last), Value);
   end Compilation_Detail;

   function Renewable (Fence : Candidate_Fence) return Boolean is
      Cause : constant String := T (Fence.Cause);
   begin
      if Ada.Strings.Fixed.Index (Cause, Exhausted & Compilation'Image & ":") = 1 then
         return Cause'Length in Exhausted'Length + Compilation'Image'Length + 67 .. 1_024;
      end if;
      for Why in Missed_Target .. Introduced_Regression loop
         declare
            Start : constant String := Exhausted & Why'Image & ":";
         begin
            if Cause'Length = Start'Length + 64 and then Cause (1 .. Start'Length) = Start
              and then (for all Ch of Cause (Start'Length + 1 .. Cause'Last) => Ch in '0' .. '9' | 'a' .. 'f')
            then return True; end if;
         end;
      end loop;
      return False;
   end Renewable;

   function Identity (Candidate : C.Evidence; Why : Reason; Receipt : String) return String is
     (I.Canonical_Digest ([I.Text_Value (Prefix), I.Text_Value (C.Qualification_Binding (Candidate)),
                           I.Text_Value (Why'Image), I.Text_Value (Receipt)]));

   procedure Load
     (Item : in out Store; Key : String; Work : out Schema.Work_Item; Row : out Stored_Entity;
      Value : out C.Evidence; Fence : aliased out Candidate_Fence; Attempts : out Positive;
      Result : out Operation_Result; Expired : access Boolean := null) is
      Mapping : Schema.Dispatch;
      Op : I.Operation_Id;
      Lease : Stored_Entity;
   begin
      Read (Item, Key, Row, Result);
      if Result.Kind /= Success then return; end if;
      Decoding.Read_Work (Item, Key, Work, Result);
      if Result.Kind /= Success then return; end if;
      Read_Candidate (Item, Key, Value, Result, Fence'Access);
      if Result.Kind /= Success then return; end if;
      Decoding.Read_Active_Dispatch (Item, T (Work.Global_Remediation), Mapping, Result);
      if Result.Kind /= Success then return; end if;
      D.Latest_Execution_Attempt (Item, T (Mapping.Dispatch_Id), Attempts, Op, Result);
      if Result.Kind /= Success then return; end if;
      if Mapping.Work_Id /= Key or else Mapping.Native_Task_Id /= Value.Native.Task_Id
        or else Value.Native.Operation_Id /= D.Operation_Name (Op)
        or else Length (Value.Candidate_Id) = 0 or else Length (Value.Qualification_Digest) > 0
        or else Length (Value.Integration_Operation) > 0 or else Length (Value.Integrated_Native_Source) > 0
        or else Length (Value.Final_Verification) > 0 or else Row.Terminal or else Row.State /= Work.State'Image
      then
         Result := Make_Result (Stale_Evidence, "correction subject changed");
         return;
      end if;
      Read (Item, "lease:project-execution:" & I.Canonical_Digest
            ([I.Text_Value (T (Work.Project.Quality_Database_Id)),
              I.Number_Value (Seconds (Work.Project.Quality_Project_Id)),
              I.Text_Value (T (Work.Project.Canonical_Path))]), Lease, Result);
      if Result.Kind /= Success then return; end if;
      if Lease.Kind /= Lease_Record or else Lease.State /= Fence.Owner or else Lease.Generation /= Fence.Generation
        or else Seconds'Value (T (Lease.Payload)) = 0
      then
         Result := Make_Result (Authorization_Required, "correction lease changed");
      elsif Seconds'Value (T (Lease.Payload)) <= Clock then
         if Expired = null then
            Result := Make_Result (Authorization_Required, "correction lease expired");
         else
            Expired.all := True;
         end if;
      end if;
   exception
      when Constraint_Error => Result := Make_Result (Integrity_Error, "invalid correction lease");
   end Load;

   procedure Renew
     (Item : in out Store; Work_Id : String; Completed : Positive; Result : out Operation_Result) is
      Work : Schema.Work_Item;
      Row : Stored_Entity;
      Value : C.Evidence;
      Fence : aliased Candidate_Fence;
      Attempts : Positive;
      Expired : aliased Boolean := False;
   begin
      Load (Item, Work_Id, Work, Row, Value, Fence, Attempts, Result, Expired'Access);
      if Result.Kind /= Success then return; end if;
      if Work.State /= M.Needs_Intervention or else Attempts /= Completed or else not Renewable (Fence)
        or else (if Ada.Strings.Fixed.Index (T (Fence.Cause), Exhausted & Compilation'Image & ":") = 1
                 then Value.Assessment_Run /= 0 or else Compilation_Detail (Fence, Value) = ""
                 else Value.Assessment_Run = 0 or else Length (Value.Preliminary_Report) = 0)
      then
         Result := Make_Result (Not_Ready, "no matching exhausted correction");
         return;
      end if;
      Advance_Candidate
        (Item, Value, Work.State, M.Blocked, Row.Generation, T (Fence.Owner),
         Fence.Generation + Boolean'Pos (Expired), Clock,
         Prefix & Slice (Fence.Cause, Exhausted'Length + 1, Length (Fence.Cause)),
         Result, Token'Access, Restart_Verification => Expired);
   end Renew;

   procedure Schedule
     (Item : in out Store; Value : C.Evidence; Gates : Q.Witness_Set; Output : Boolean;
      Maximum_Attempts : Positive; Result : out Operation_Result; Diagnostic : String := "") is
      Row : Stored_Entity;
      Work : Schema.Work_Item;
      Current : C.Evidence;
      Fence : aliased Candidate_Fence;
      Attempts : Positive;
      Why : Reason := Audit_Output;
      Receipt : Unbounded_String;
      At_Time : Seconds;
   begin
      Load (Item, T (Value.Work_Id), Work, Row, Current, Fence, Attempts, Result);
      if Result.Kind /= Success then return; end if;
      At_Time := Clock;
      if not C.Preserves (Current, Value) or else Length (Value.Qualification_Digest) /= 0
        or else Length (Value.Integration_Operation) /= 0 or else Length (Value.Integrated_Native_Source) /= 0
        or else Length (Value.Final_Verification) /= 0
      then Result := Make_Result (Stale_Evidence, "correction evidence differs"); return; end if;
      if Diagnostic /= "" then
         if Work.State /= M.Candidate_Assessing or else Value.Assessment_Run /= 0
           or else C.Encode (Value) /= C.Encode (Current) or else Length (Value.Preliminary_Report) /= 0
           or else Compiler_Diagnostics.Read (Diagnostic, Current) = ""
         then Result := Make_Result (Invalid_Request, "wrong compiler subject"); return; end if;
         Why := Compilation;
         Receipt := To_Unbounded_String (Diagnostic);
      elsif Output then
         if Work.State /= M.Candidate_Assessing or else Value.Assessment_Run /= 0
           or else C.Encode (Value) /= C.Encode (Current)
           or else Work.Finding_Identities /= "programme-audit-v1:TASK-12E-07:"
             & "3a47507105e3014a398840999e1decedaa6e112a4c0faf8d6b5142ae828cedab:"
             & "fe365fce66e8f0df0fccfe95d179b96d51c3ccc4bb31dd1b86d45cccc869e1ac"
         then Result := Make_Result (Invalid_Request, "wrong documentary subject"); return; end if;
         Receipt := Value.Manifest_Digest;
      else
         if Work.State /= M.Candidate_Verifying or else Length (Value.Preliminary_Report) = 0 then
            Result := Make_Result (Not_Ready, "no preliminary assessment"); return;
         end if;
         declare
            Subject : constant Unbounded_String := To_Unbounded_String (C.Qualification_Binding (Value));
            Policy : constant Unbounded_String := To_Unbounded_String
              (Q.Policy_Binding (T (Work.Effective_Policy_Digest), T (Work.Protection_Policy_Digest)));
            Failed : Boolean := False;
         begin
            for Gate in Q.Gate_Kind loop
               if Gate in Q.Freshness | Q.Scope | Q.Target | Q.Regression then
                  Result := Q.Check_Witness (Gate, Gates (Gate), Subject, Policy, At_Time, At_Time);
                  if Gate = Q.Target and then (Gates (Gate).Evidence_Id /= Value.Preliminary_Report
                    or else (Result.Kind = Success) /= Value.Target_Satisfied)
                  then Result := Make_Result (Integrity_Error, "target evidence differs"); return; end if;
                  if Result.Kind = Negative_Result and then Gate in Q.Target | Q.Regression then
                     Failed := True;
                     Why := (if Gate = Q.Target then Missed_Target else Introduced_Regression);
                  elsif Result.Kind /= Success then return;
                  end if;
               end if;
            end loop;
            if not Failed then Result := Make_Result (Invalid_Request, "no actionable failure"); return; end if;
            Receipt := To_Unbounded_String (I.Canonical_Digest
              ([I.Text_Value (Q.Witness_Digest (Q.Target, Gates (Q.Target))),
                I.Text_Value (Q.Witness_Digest (Q.Regression, Gates (Q.Regression)))]));
         end;
      end if;
      Advance_Candidate
        (Item, Value, Work.State, (if Attempts < Maximum_Attempts then M.Blocked else M.Needs_Intervention),
         Row.Generation, T (Fence.Owner), Fence.Generation, At_Time,
         (if Attempts < Maximum_Attempts then Prefix else "repair-exhausted:") & Why'Image & ":" & T (Receipt),
         Result, Token'Access);
      if Result.Kind = Success and then Attempts >= Maximum_Attempts then
         Result := Make_Result (Resource_Limit, "remediation attempt budget exhausted");
      end if;
   end Schedule;

   procedure Reject
     (Item : in out Store; Value : C.Evidence; Gates : Q.Witness_Set;
      Maximum_Attempts : Positive; Result : out Operation_Result) is
   begin
      Schedule (Item, Value, Gates, False, Maximum_Attempts, Result);
   end Reject;

   procedure Reject_Compilation
     (Item : in out Store; Value : C.Evidence; Report : Compiler_Diagnostics.Report;
      Maximum_Attempts : Positive; Result : out Operation_Result) is
      Data : constant String := Compiler_Diagnostics.Receipt (Report, Value);
   begin
      if Data = "" then
         Result := Make_Result (Invalid_Request, "no matching compiler rejection");
         return;
      end if;
      Schedule (Item, Value, [others => <>], False, Maximum_Attempts, Result, Data);
   end Reject_Compilation;

   procedure Reject_Output
     (Item : in out Store; Value : C.Evidence;
      Maximum_Attempts : Positive; Result : out Operation_Result) is
   begin
      Schedule (Item, Value, [others => <>], True, Maximum_Attempts, Result);
   end Reject_Output;

   procedure Resume
     (Item : in out Store; Work_Id : String; Maximum_Attempts : Positive;
      Reset : not null access procedure
        (Work : Schema.Work_Item; Value : C.Evidence; Why : Reason; Identity : String; Result : out Operation_Result);
      Result : out Operation_Result) is
      Work : Schema.Work_Item;
      Row : Stored_Entity;
      Value : C.Evidence;
      Fence : aliased Candidate_Fence;
      Attempts : Positive;
   begin
      Load (Item, Work_Id, Work, Row, Value, Fence, Attempts, Result);
      if Result.Kind /= Success then return; end if;
      if Work.State /= M.Blocked or else not Pending (Fence) or else Attempts >= Maximum_Attempts then
         Result := Make_Result (Not_Ready, "no authorized correction remains"); return;
      end if;
      for Why in Reason loop
         declare
            Start : constant String := Prefix & Why'Image & ":";
            Cause : constant String := T (Fence.Cause);
         begin
            if Ada.Strings.Fixed.Index (Cause, Start) = 1 and then
              (if Why = Compilation then Compilation_Detail (Fence, Value) /= ""
               else Cause'Length = Start'Length + 64)
            then
               declare
                  Id : constant String := Identity (Value, Why, Cause (Start'Length + 1 .. Cause'Last));
               begin
                  Reset (Work, Value, Why, Id, Result);
                  if Result.Kind /= Success then return; end if;
                  Advance_Candidate (Item, Value, M.Blocked, M.Queued, Row.Generation, T (Fence.Owner),
                                     Fence.Generation, Clock, "repair-complete:" & Id, Result, Token'Access);
                  return;
               end;
            end if;
         end;
      end loop;
      Result := Make_Result (Integrity_Error, "correction receipt malformed");
   end Resume;
end Quality_Manager.Storage.Corrections;
