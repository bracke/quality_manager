with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Quality_Manager.Identities; use Quality_Manager.Identities;
with Quality_Manager.Frames;

package body Quality_Manager.Storage.Inbox.Summaries is
   use Results;
   use Notifications;
   package Evidence_Maps is new Ada.Containers.Indefinite_Ordered_Maps (String, String);

   procedure Publish
     (Item : in out Store; Interval : Frequency; Start, Now : Timestamp;
      Observations : Batch; Summary : out Text; Result : out Operation_Result) is
      Day : constant := 86_400;
      Width : constant Long_Long_Integer := (if Interval = Daily then Day else 7 * Day);
      Offset : constant Long_Long_Integer := (if Interval = Daily then 0 else 4 * Day);
      Evidence : Evidence_Maps.Map;
      Bytes : Text;
      Name : constant String := "notice-summary:" & Interval'Image & ":" & Start'Image;
   begin
      Summary := Null_Unbounded_String;
      if (Start - Offset) mod Width /= 0 or else Now - Start < Width or else Observations'Length = 0 then
         Result := Make_Result (Invalid_Request, "missing or incomplete UTC period");
         return;
      elsif Observations'Length > Maximum_Observations then
         Result := Make_Result (Resource_Limit, "summary observation limit exceeded");
         return;
      end if;
      for Sample of Observations loop
         declare
            M : Message renames Sample.Value;
            Token : constant String := M.Notice.Evidence_Id & Sample.Occurred'Image;
         begin
            if Sample.Occurred < Start or else Sample.Occurred - Start >= Width then
               Result := Make_Result (Invalid_Request, "observation outside notification period");
               return;
            end if;
            Result := Verify (M.Notice, Routine_Success, To_String (M.Owner), To_String (M.Subject),
                              To_String (M.Occurrence), To_String (M.Evidence));
            if Result.Kind /= Success then return; end if;
            if Evidence.Contains (M.Notice.Id) and then Evidence.Element (M.Notice.Id) /= Token then
               Result := Make_Result (Integrity_Error, "duplicate occurrence differs");
               return;
            end if;
            Evidence.Include (M.Notice.Id, Token);
         end;
      end loop;
      for Position in Evidence.Iterate loop
         Frames.Put (Bytes, Evidence_Maps.Key (Position));
         Frames.Put (Bytes, Evidence_Maps.Element (Position));
      end loop;
      declare
         Digest_Value : constant String := Canonical_Digest
           ([Text_Value ("success-summary-v1"), Text_Value (Identity (Item)), Text_Value (Name),
             Text_Value (To_String (Bytes))]);
         Report : constant Text := To_Unbounded_String
           ("cause=" & Interval'Image & " successes" & Evidence.Length'Image & " UTC start" & Start'Image
            & ASCII.LF & "evidence=" & Digest_Value);
      begin
         Put (Item, (Internal_Id => 1, Kind => Event_Record, Entity_Key => To_Unbounded_String (Name),
                     State => To_Unbounded_String ("SUCCESS_SUMMARY_V1"), Payload => Report,
                     Terminal => True, Generation => 1), Result);
         if Result.Kind = Success then Summary := Report; end if;
      end;
   end Publish;
end Quality_Manager.Storage.Inbox.Summaries;
