with GNAT.SHA256;

package body Quality_Manager.Storage.Stages is
   use Ada.Strings.Unbounded;
   use Results;

   function Address (Run : String; Phase : Step) return String is
     (GNAT.SHA256.Digest ("production-stage-v1:" & Run & ":" & Phase'Image));

   function Header (Run, Contract, Previous : String; Phase : Step) return String is
     ("production-stage-v1:" & Run & ":" & Phase'Image & ":" & Contract & ":" & Previous & ":");

   function Valid (Run, Contract : String) return Boolean is
     (Production.Hex (Run) and then Production.Hex (Contract));

   procedure Resolve
     (Item : in out Store; Contract : Production.Binding; Run : String; Phase : Step;
      Value : out Receipt; Result : out Operation_Result) is
      Frozen : constant String := Production.Fingerprint (Contract);
      Prior : Text := To_Unbounded_String (Frozen);
      Data : Text;
   begin
      Value := (others => <>);
      if not Valid (Run, Frozen) then
         Result := Make_Result (Invalid_Request);
         return;
      end if;
      for Current in Step'First .. Phase loop
         Inbox_Event (Item, Address (Run, Current), False, Data, Result, Stage => True);
         if Result.Kind /= Success then return; end if;
         declare
            Prefix : constant String := Header (Run, Frozen, To_String (Prior), Current);
            Start : constant Positive := Prefix'Length + 65;
         begin
            if Length (Data) not in Start .. Start + Maximum_Evidence - 1
              or else Slice (Data, 1, Prefix'Length) /= Prefix
            then
               Result := Make_Result (Integrity_Error, "qualification chain differs");
               return;
            end if;
            declare
               Bytes : constant String := Slice (Data, Start, Length (Data));
               Hash : constant String := GNAT.SHA256.Digest (Bytes);
               Digest : constant Text := To_Unbounded_String (GNAT.SHA256.Digest (To_String (Data)));
            begin
               if Hash /= Slice (Data, Start - 64, Start - 1) then
                  Result := Make_Result (Integrity_Error, "qualification evidence differs");
                  return;
               end if;
               if Current = Phase then
                  Value := (Prior, Digest, To_Unbounded_String (Hash), To_Unbounded_String (Bytes));
               end if;
               Prior := Digest;
            end;
         end;
      end loop;
   end Resolve;

   procedure Append
     (Item : in out Store; Contract : Production.Binding; Run : String; Phase : Step;
      Previous, Evidence, Evidence_SHA256 : String; Value : out Receipt; Result : out Operation_Result) is
      Frozen : constant String := Production.Fingerprint (Contract);
      Prior : Receipt;
      Data : Text;
   begin
      Value := (others => <>);
      if not Valid (Run, Frozen) or else not Production.Hex (Previous)
        or else Evidence'Length not in 1 .. Maximum_Evidence or else Evidence_SHA256 /= GNAT.SHA256.Digest (Evidence)
      then
         Result := Make_Result (Invalid_Request);
         return;
      end if;
      if Phase = Baseline then
         Prior.Digest := To_Unbounded_String (Frozen);
      else
         Resolve (Item, Contract, Run, Step'Pred (Phase), Prior, Result);
         if Result.Kind /= Success then return; end if;
      end if;
      if Prior.Digest /= Previous then
         Result := Make_Result (Stale_Evidence);
         return;
      end if;
      Data := To_Unbounded_String (Header (Run, Frozen, Previous, Phase) & Evidence_SHA256 & Evidence);
      Inbox_Event (Item, Address (Run, Phase), True, Data, Result, Stage => True);
      if Result.Kind = Success then
         Value := (Prior.Digest, To_Unbounded_String (GNAT.SHA256.Digest (To_String (Data))),
                   To_Unbounded_String (Evidence_SHA256), To_Unbounded_String (Evidence));
      end if;
   end Append;
end Quality_Manager.Storage.Stages;
