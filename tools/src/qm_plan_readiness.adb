with Ada.Command_Line; use Ada.Command_Line;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada_Quality.Checks;
with Quality_Manager.Model;
with Quality_Manager.Results;
with Quality_Manager.Storage.Decoding;
with Quality_Manager.Storage.Schema;

--  Source comparison only. No policy, signing, dispatch or approval authority.
procedure QM_Plan_Readiness is
   package S renames Quality_Manager.Storage;
   package R renames Quality_Manager.Results;
   package M renames Quality_Manager.Model;
   package Groups is new Ada.Containers.Indefinite_Ordered_Maps (String, Natural);
   use type R.Result_Kind;
   use type M.Work_State;
   DB : S.Store;
   Rows : S.Entity_Vectors.Vector;
   Status : R.Operation_Result;
   Counts : Groups.Map;
   Matched, Stale : Natural := 0;
   Invalid : exception;
   procedure Require (Ok : Boolean) is
   begin
      if not Ok then raise Invalid; end if;
   end Require;
begin
   Set_Exit_Status (Failure);
   if Argument_Count < 4 then
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "expected SNAPSHOT STORE_ID QUALITY_ID PROJECT_ROOT...");
      return;
   end if;
   S.Open (DB, Argument (1), False, Status, Require_Existing => True);
   Require (Status.Kind = R.Success and then S.Identity (DB) = Argument (2) and then Argument (2) /= "");
   S.List (DB, S.Work_Item_Record, Rows, 100_000, Status);
   Require (Status.Kind = R.Success);
   S.Close (DB, Status);
   Require (Status.Kind = R.Success);
   declare
      Sources : array (4 .. Argument_Count) of Unbounded_String;
      function Position (Root : Unbounded_String) return Positive is
      begin
         for J in Sources'Range loop
            if Argument (J) = Root then return J; end if;
         end loop;
         raise Invalid;
      end Position;
   begin
      for J in Sources'Range loop
         Require (Argument (J)'Length > 1 and then Argument (J) (1) = '/'
                  and then Position (To_Unbounded_String (Argument (J))) = J);
         Sources (J) := To_Unbounded_String (Ada_Quality.Checks.Source_Fingerprint (Argument (J)));
         Require (Length (Sources (J)) > 0);
      end loop;
      for Row of Rows loop
         if Row.State = M.Awaiting_Approval'Image then
            declare
               Work : S.Schema.Work_Item;
            begin
               S.Decoding.Decode_Work (Row, Work, Status);
               Require (Status.Kind = R.Success and then Work.State = M.Awaiting_Approval
                        and then Work.Project.Quality_Database_Id = Argument (3)
                        and then Length (Work.Planned_Source_Fingerprint) > 0);
               declare
                  Root : constant Positive := Position (Work.Project.Canonical_Path);
                  Same : constant Boolean := Work.Planned_Source_Fingerprint = Sources (Root);
                  Key : constant String := "project=" & Work.Project.Quality_Project_Id'Image
                    & " plan=" & To_String (Work.Improve_Plan_Id) & " revision=" & Work.Improve_Revision'Image
                    & " planned=" & To_String (Work.Planned_Source_Fingerprint)
                    & " current=" & To_String (Sources (Root));
               begin
                  Counts.Include (Key, (if Counts.Contains (Key) then Counts.Element (Key) + 1 else 1));
                  if Same then Matched := Matched + 1; else Stale := Stale + 1; end if;
               end;
            end;
         end if;
      end loop;
      for J in Sources'Range loop
         Require (Sources (J) = Ada_Quality.Checks.Source_Fingerprint (Argument (J)));
      end loop;
   end;
   for Cursor in Counts.Iterate loop
      Ada.Text_IO.Put_Line (Groups.Key (Cursor) & " pending=" & Groups.Element (Cursor)'Image);
   end loop;
   Ada.Text_IO.Put_Line ("source_match=" & Matched'Image & " stale=" & Stale'Image);
   Set_Exit_Status (Success);
exception
   when others =>
      if S.Is_Open (DB) then S.Close (DB, Status); end if;
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "plan source comparison unavailable");
end QM_Plan_Readiness;
