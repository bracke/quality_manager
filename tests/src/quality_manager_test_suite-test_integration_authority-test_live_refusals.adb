with QM_Storage_Faults;

separate (Quality_Manager_Test_Suite.Test_Integration_Authority)
procedure Test_Live_Refusals is
   Directory : constant String := Hostkit.FS.Create_Temporary_Directory ("qm-integration-live-refusals-");
   Local : S.Store;
   Denied : Unbounded_String;
   Ignored : Unbounded_String;
begin
   S.Close (Store, Result);
   Check ("close original authority before isolated refusal cases");
   for Case_Number in 1 .. 4 loop
      declare
         Copy_Path : constant String := Directory & "/case" & Ada.Strings.Fixed.Trim
           (Case_Number'Image, Ada.Strings.Both) & ".database";
      begin
         Ada.Directories.Copy_File (Path, Copy_Path);
         if Case_Number = 3 then
            Ignored := To_Unbounded_String (QM_Storage_Faults.Replace
              (Copy_Path, "integration-context:" & To_String (Context.Native (C.Integration_Operation))
               & ":payload:1", 4, "00"));
         elsif Case_Number = 4 then
            Ignored := To_Unbounded_String (QM_Storage_Faults.Replace
              (Copy_Path, "integration-authorization:" & To_String (Context.Native (C.Integration_Operation)),
               3, "0" & Ada.Strings.Fixed.Trim (Now'Image, Ada.Strings.Both)));
         end if;
         S.Open (Local, Copy_Path, True, Result);
         Check ("open isolated live authority refusal");
         if Case_Number = 1 then
            S.Put
              (Local, (Kind => S.Event_Record, Entity_Key => To_Unbounded_String
                ("approval-rejection:" & To_String (Context.Integration_Approval)),
                State => To_Unbounded_String ("REJECTED"), Payload => To_Unbounded_String ("operator revoked apply"),
                Terminal => True, Generation => 1, others => <>), Result);
            Check ("revoke separate integration approval after authorization");
         elsif Case_Number = 2 then
            S.Release_Lease
              (Local, To_String (Context.Native (C.Lease_Resource)), To_String (Context.Native (C.Lease_Owner)),
               Fence, Result);
            Check ("release exact previously qualified project fence");
         end if;
         S.Authorize_Qualified_Integration (Local, C.Encode_Request (Context.Native), Now, Denied, Result);
         Assert (Result.Kind = (case Case_Number is
                   when 1 | 2 => Authorization_Required, when 3 => Integrity_Error, when others => Stale_Evidence)
                 and then Length (Denied) = 0,
                 "cached decision cannot bypass live authority or retained evidence: " & Result.Kind'Image
                 & " " & Message (Result));
         S.Close (Local, Result);
         Check ("close isolated authority refusal");
      end;
   end loop;
   S.Open (Store, Path, True, Result);
   Check ("reopen unchanged original authority after isolated refusals");
   Authorize;
   Assert (Reply = Original, "isolated failures preserve the unrelated original authority decision");
   for Prefix of Quality_Manager.CLI.Argument_Vectors.Vector'
     (["integration-context:", "integration-authorization:", "integration-outcome:",
       "integration-work:", "integration-fence:"])
   loop
      Row := (Kind => S.Event_Record, Entity_Key => To_Unbounded_String (Prefix & "forged"),
              State => To_Unbounded_String ("forged"), Payload => To_Unbounded_String ("caller-supplied"),
              Terminal => True, Generation => 1, others => <>);
      S.Put (Store, Row, Result);
      Check ("generic insert cannot mint integration authority", Authorization_Required);
      S.Put_Current (Store, Row, Result);
      Check ("generic update cannot mint integration authority", Authorization_Required);
   end loop;
end Test_Live_Refusals;
