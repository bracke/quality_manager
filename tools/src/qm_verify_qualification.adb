with Ada.Command_Line; use Ada.Command_Line;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Quality_Manager.Production.Reports;
with Quality_Manager.Results;
with Quality_Manager.Storage.Stages;

--  Unattended reader. Only the scheduler supplies the expected identities.
procedure QM_Verify_Qualification is
   package P renames Quality_Manager.Production;
   package R renames Quality_Manager.Results;
   package S renames Quality_Manager.Storage;
   use type R.Result_Kind;
   Contract : P.Binding;
   DB : S.Store;
   Decision : S.Stages.Receipt;
   Status, Closed : R.Operation_Result;

   procedure Reject (Reason : String) is
   begin
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "qualification refused: " & Reason);
      Set_Exit_Status (Failure);
   end Reject;
begin
   Set_Exit_Status (Failure);
   if Argument_Count /= 15 then
      Reject ("expected DB LEDGER PUBLIC REPORT RUN CONTRACT DECISION AQ AQS IMPROVE MR QM DEPLOYMENT POLICY VERIFIER");
      return;
   end if;
   for Owner in P.Repository loop
      Contract.Sources (Owner) := To_Unbounded_String (Argument (8 + P.Repository'Pos (Owner)));
   end loop;
   Contract.Deployment := To_Unbounded_String (Argument (13));
   Contract.Policy := To_Unbounded_String (Argument (14));
   Contract.Verifier := To_Unbounded_String (Argument (15));
   if not P.Hex (Argument (5)) or else not P.Hex (Argument (6)) or else not P.Hex (Argument (7))
     or else P.Fingerprint (Contract) /= Argument (6)
   then
      Reject ("invalid run, contract or decision binding");
      return;
   end if;
   S.Open (DB, Argument (1), Writable => False, Result => Status, Require_Existing => True);
   if Status.Kind /= R.Success then
      Reject ("store " & Status.Kind'Image);
      return;
   end if;
   S.Stages.Resolve (DB, Contract, Argument (5), S.Stages.Decision, Decision, Status);
   if Status.Kind = R.Success then
      if Decision.Digest /= Argument (7) then
         Reject ("decision mismatch");
         S.Close (DB, Closed);
         return;
      end if;
      P.Reports.Verify_Report (DB, Contract, Argument (5), Argument (2), Argument (3), Argument (4), Status);
   end if;
   S.Close (DB, Closed);
   if Status.Kind /= R.Success then
      Reject ("evidence " & Status.Kind'Image);
   elsif Closed.Kind /= R.Success then
      Reject ("close " & Closed.Kind'Image);
   else
      Ada.Text_IO.Put_Line ("verified run=" & Argument (5) & " decision=" & Argument (7)
                            & " activation_authorized=false");
      Set_Exit_Status (Success);
   end if;
exception
   when others =>
      Reject ("verification error");
      if S.Is_Open (DB) then S.Close (DB, Closed); end if;
end QM_Verify_Qualification;
