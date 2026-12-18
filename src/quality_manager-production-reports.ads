with Quality_Manager.Storage;

--  Signed qualification reports for independently attested operating evidence.
package Quality_Manager.Production.Reports is
   procedure Export_Report
     (Item : in out Storage.Store; Contract : Binding;
      Run, Ledger_Path, Public_Key_Path, Private_Key_Path, Report_Path : String;
      Result : out Results.Operation_Result);
   --  Export a fresh report and detached signature after complete ledger validation.

   procedure Verify_Report
     (Item : in out Storage.Store; Contract : Binding;
      Run, Ledger_Path, Public_Key_Path, Report_Path : String;
      Result : out Results.Operation_Result);
   --  Reconstruct exact report bytes from the stored chain and recheck the signature.
end Quality_Manager.Production.Reports;
