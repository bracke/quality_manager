with Ada_Quality_Summary.Repository.Quiescence;
with Quality_Manager.Storage.Portfolio.Reports;
with Quality_Manager.CLI;
with Quality_Manager.Storage.Portfolio.Scheduling;
with Quality_Manager.Storage.Portfolio.Downstream;
with GNAT.OS_Lib;

separate (QM_Owner_Candidate_Checks_Tests.Check_Owners)
procedure Check_Downstream (Accepted : C.Evidence; Original_Fence : Interfaces.Unsigned_64) is
   package G renames Quality_Manager.Storage.Portfolio;
   package Jobs renames G.Scheduling;
   Held, Successor : Jobs.Reservation;
   Regression_Observed, Replaced : Boolean := False;
   package D renames G.Downstream;
   package Files renames Project_Tools.Files;
   package I renames Quality_Manager.Identities;
   function U (Value : String) return Unbounded_String renames To_Unbounded_String;
   Subject : constant Ada_Quality.Candidate_Sources.View := Ada_Quality.Candidate_Sources.Resolve
     (Project, To_String (Accepted.Candidate_Id), Ada.Command_Line.Argument (2));
   Graph : G.Graph;
   Packet : Q.Request;
   Value : C.Evidence := Accepted;
   Document, Digest : Unbounded_String;
   type Scenario is (Missing, Failed, Foreign, Unsupported, Duplicate, Expired, Size_Regression, Lost_Lease, Passing);
   Mode : Scenario;
   Count : Natural;

   procedure Check_Summary is
      package Summary renames Ada_Quality_Summary.Repository;
      package Holds renames Summary.Quiescence;
      Guard : constant Holds.Guard := Holds.Hold (Quality, To_String (Quality_Identity));
      Data : constant Summary.Snapshot := Holds.Load (Guard);
   begin
      pragma Assert (Holds.Ready (Guard) and then Summary.Identity (Data) = Graph.Snapshot
                     and then Summary.Project (Data, Project_Id).Path = Project
                     and then Summary.Current_Run (Data, Project_Id) = Baseline,
                     "candidate replaced registered baseline or changed report snapshot");
   end Check_Summary;

   procedure Replace_Leases is
      Prior : Jobs.Reservation := Held;
      task Rival;
      task body Rival is
         Reply : Quality_Manager.Results.Operation_Result;
      begin
         Jobs.Release (Store, Prior, Reply);
         if Reply.Kind = Quality_Manager.Results.Success then
            Jobs.Reserve (Store, 1, Quality, To_String (Work.Work_Id), "owner-fixture", Now + 3_600, Successor, Reply);
            Replaced := Reply.Kind = Quality_Manager.Results.Success
              and then Jobs.Fence (Successor) > Jobs.Fence (Held);
         end if;
      end Rival;
   begin
      null;
   end Replace_Leases;

   procedure Check_Reports (Valid : Boolean) is
      package Reports renames G.Reports;
      Coordinator_Id : constant String := S.Identity (Store);
      function Query (Action, Id, Qualification : String) return String is
         Args : Quality_Manager.CLI.Argument_Vectors.Vector :=
           [Action, "--database", Coordinator, "--coordinator", Coordinator_Id, "--assessment",
            To_String (Quality_Identity), "--generation", "1", "--registry", Quality,
            "--candidate", Id, "--work", To_String (Work.Work_Id)];
      begin
         if Action = "verify" then
            Args.Append ("--qualification");
            Args.Append (Qualification);
         end if;
         return Reports.Run (Args);
      end Query;

      Id : constant String := To_String (Accepted.Candidate_Id);
      Receipt : constant String := To_String (Digest);
      procedure Refuse (Action, Candidate_Key, Key : String) is
      begin
         declare
            Output : constant String := Query (Action, Candidate_Key, Key);
         begin
            raise Program_Error with "unexpected evidence " & Output;
         end;
      exception
         when G.Unavailable => null;
      end Refuse;
   begin
      S.Close (Store, Result);
      Must ("close before read-only dependency reports");
      if Valid then
         declare
            Impact : constant String := Query ("impact", Id, "");
            Verification : constant String := Query ("verify", Id, Receipt);
         begin
            pragma Assert (Ada.Strings.Fixed.Index (Impact, Id) > 0
                           and then Ada.Strings.Fixed.Index (Impact, """mandatory_consumers"":[") > 0
                           and then Ada.Strings.Fixed.Index (Verification, """verified"":true") > 0
                           and then Ada.Strings.Fixed.Index (Verification, Receipt) > 0
                           and then Ada.Strings.Fixed.Index (Verification, """evidence"":""peer""") > 0
                           and then Ada.Strings.Fixed.Index (Verification, """evidence"":""consumer""") > 0);
         end;
         Refuse ("impact", String'(1 .. 64 => '0'), "");
         Refuse ("verify", Id, String'(1 .. 64 => '0'));
      else
         Refuse ("verify", Id, Receipt);
      end if;
      S.Open (Store, Coordinator, True, Result);
      Must ("reopen after read-only dependency reports");
   end Check_Reports;

   procedure Register (Name : String) is
      Path : constant String := Root & "/" & Name;
      Id : Positive;
   begin
      if Name = "peer" then
         Ada.Directories.Create_Path (Path & "/alire");
         Files.Write_Raw_File
           (Path & "/alire.toml", Ada.Strings.Fixed.Replace_Slice
              (Files.Read_Raw_File (Root & "/consumer/alire.toml"), 9, 16, Name));
         Ada.Directories.Copy_File (Root & "/consumer/alire/alire.lock", Path & "/alire/alire.lock");
      end if;
      Files.Write_Raw_File (Path & "/probe.adb", "with Hello; procedure Probe is begin Hello; end Probe;" & LF);
      Files.Write_Raw_File
        (Path & "/probe.gpr", "project Probe is for Source_Dirs use (""."", ""../project/src"");" & LF
         & "for Object_Dir use ""obj""; for Main use (""probe.adb""); end Probe;" & LF);
      Id := Ada_Quality.Storage.Registry.Add_Project (Quality_Store, Path);
      pragma Assert (Id /= Project_Id);
   end Register;

   procedure Inspect (Consumer : G.Vertex; Path, Challenge : String; Answer : out D.Observation) is
      Request : P.Request;
      Outcome : P.Execution_Result;
      Builder : GNAT.OS_Lib.String_Access;
   begin
      Count := Count + 1;
      pragma Assert (Files.Read_Raw_File (Path & "/../project/src/hello.adb") = Files.Read_Raw_File (Replacement));
      pragma Assert (Files.Read_Raw_File (Path & "/alire.toml") =
                     Files.Read_Raw_File (To_String (Consumer.Source.Root) & "/alire.toml"));
      if Mode = Passing then
         Builder := GNAT.OS_Lib.Locate_Exec_On_Path ("gprbuild");
         Request.Executable := U (Builder.all);
         GNAT.OS_Lib.Free (Builder);
         Request.Arguments.Append (U ("-q"));
         Request.Arguments.Append (U ("-p"));
         Request.Arguments.Append (U ("-Pprobe.gpr"));
         Request.Working_Directory := U (Path);
         Request.Environment.Append (U ("PATH=" & Ada.Environment_Variables.Value ("PATH")));
         P.Execute (Request, Outcome);
         if Outcome.Exit_Status /= 0 then
            Ada.Text_IO.Put_Line ("consumer build failed " & To_String (Outcome.Error_Output));
         end if;
         pragma Assert (Outcome.Started and then Outcome.Exit_Status = 0 and then not Outcome.Timed_Out,
                        To_String (Outcome.Error_Output));
      end if;
      Answer := (1, Q.Satisfied, U (Challenge), Consumer.Source.Crate, U (GNAT.SHA256.Digest (Challenge)),
                 Now, Now + 900);
      if Mode = Duplicate then Answer.Evidence_Id := U ("same"); end if;
      if Count = 2 then
         case Mode is
            when Missing => Answer := (others => <>);
            when Failed => Answer.State := Q.Rejected;
            when Foreign => Answer.Binding := U ("foreign");
            when Unsupported => Answer.Version := 2;
            when Expired => Answer.Valid_Until := Now;
            when Size_Regression =>
               --  This consumer's fixture policy forbids any increase in dependency source bytes.
               Regression_Observed := Files.Read_Raw_File (Path & "/../project/src/hello.adb")'Length
                 > Files.Read_Raw_File (Project & "/src/hello.adb")'Length;
               if Regression_Observed then Answer.State := Q.Rejected; end if;
            when Lost_Lease => Replace_Leases;
            when others => null;
         end case;
      end if;
   end Inspect;
begin
   Ada_Quality.Storage.Open (Quality_Store, Quality);
   Register ("consumer");
   Register ("peer");
   Ada_Quality.Storage.Close (Quality_Store);
   S.Open (Store, Coordinator, True, Result);
   Must ("open for downstream");
   Graph := G.Capture (Store, 1, Quality, To_String (Quality_Identity));
   pragma Assert (Natural (D.Mandatory (Graph, Work.Project).Length) = 2);
   Check_Summary;
   Packet.Candidate := Accepted;
   Packet.Policy_Digest := U (Q.Policy_Binding (To_String (Work.Effective_Policy_Digest),
                                                To_String (Work.Protection_Policy_Digest)));
   Packet.Lease_Owner := U ("owner-fixture");
   Packet.Lease_Generation := Original_Fence;
   Packet.Lease_Resource := U ("project-execution:" & I.Canonical_Digest
     ([I.Text_Value (To_String (Quality_Identity)), I.Number_Value (Interfaces.Unsigned_64 (Project_Id)),
       I.Text_Value (Project)]));
   S.Release_Lease (Store, To_String (Packet.Lease_Resource), "owner-fixture", Original_Fence, Result);
   Must ("release single project fence");
   Jobs.Reserve (Store, 1, Quality, To_String (Work.Work_Id), "owner-fixture", Now + 3_600, Held, Result);
   Must ("reserve downstream closure");
   Packet.Lease_Generation := Jobs.Fence (Held);
   pragma Assert (Packet.Lease_Generation > Original_Fence);
   Packet.Checked_At := Now;
   Packet.Valid_Until := Now + 1_800;
   --  Fixture witnesses isolate the Impact receipt requirement.
   for Gate in Q.Gate_Kind loop
      Packet.Gates (Gate) := (1, Q.Expected_Producer (Gate), Q.Satisfied, U (C.Qualification_Binding (Accepted)),
                              Packet.Policy_Digest, U ("fixture-" & Gate'Image), U (GNAT.SHA256.Digest (Gate'Image)),
                              Now, Now + 1_800);
   end loop;
   S.Record_Qualification (Store, Q.Encode (Packet), Now, Digest, Result);
   pragma Assert (Result.Kind = Quality_Manager.Results.Not_Ready, Quality_Manager.Results.Message (Result));
   for Case_Id in Scenario loop
      Mode := Case_Id;
      Ada.Text_IO.Put_Line ("downstream scenario " & Mode'Image);
      Count := 0;
      D.Qualify (Store, 1, Quality, Work.Project, Subject, Held, Inspect'Access, Packet, Result);
      pragma Assert (Count = 2 and then Packet.Gates (Q.Native).State = Q.Satisfied, Mode'Image & Count'Image);
      if Mode /= Passing then
         pragma Assert (Result.Kind /= Quality_Manager.Results.Success
                        and then Packet.Gates (Q.Impact).State = Q.Missing_Evidence);
      end if;
      if Mode = Size_Regression then
         pragma Assert (Regression_Observed, "size regression not measured");
      elsif Mode = Lost_Lease then
         pragma Assert (Replaced, "competing worker did not acquire the lease group");
         Held := Successor;
         Packet.Lease_Generation := Jobs.Fence (Held);
         S.Close (Store, Result);
         Must ("close after concurrent takeover");
         S.Open (Store, Coordinator, True, Result);
         Must ("reopen after concurrent takeover");
         Check_Summary;
      end if;
   end loop;
   Must ("both mandatory builds");
   pragma Assert (Packet.Gates (Q.Impact).Valid_Until = Now + 900);
   S.Close (Store, Result);
   Must ("close after mandatory builds");
   S.Open (Store, Coordinator, True, Result);
   Must ("reopen for downstream");
   S.Read_Impact (Store, Work.Project, Packet.Gates (Q.Impact), Document, Result);
   Must ("retained downstream report");
   pragma Assert (GNAT.SHA256.Digest (To_String (Document)) = Packet.Gates (Q.Impact).Evidence_Digest);
   S.Record_Qualification (Store, Q.Encode (Packet), Now, Digest, Result);
   Must ("record downstream qualification");
   Check_Reports (True);
   Check_Summary;
   Jobs.Release (Store, Held, Result);
   Must ("release downstream closure");
   Check_Reports (False);
   S.Read_Impact (Store, Work.Project, Packet.Gates (Q.Impact), Document, Result);
   pragma Assert (Result.Kind = Quality_Manager.Results.Stale_Evidence and then Length (Document) = 0);
   Jobs.Reserve (Store, 1, Quality, To_String (Work.Work_Id), "owner-fixture", Now + 3_600, Held, Result);
   Must ("reacquire downstream closure");
   S.Read_Impact (Store, Work.Project, Packet.Gates (Q.Impact), Document, Result);
   pragma Assert (Result.Kind = Quality_Manager.Results.Stale_Evidence and then Length (Document) = 0);
   Graph := G.Capture (Store, 2, Quality, To_String (Quality_Identity));
   pragma Assert (Graph.Generation = 2);
   S.Read_Impact (Store, Work.Project, Packet.Gates (Q.Impact), Document, Result);
   pragma Assert (Result.Kind = Quality_Manager.Results.Stale_Evidence and then Length (Document) = 0);
   Value.Qualification_Digest := Digest;
   S.Advance_Candidate (Store, Value, Candidate_Verifying, Candidate_Qualified, Generation,
                        "owner-fixture", Jobs.Fence (Held), Now, "superseded graph", Result);
   pragma Assert (Result.Kind = Quality_Manager.Results.Stale_Evidence, Quality_Manager.Results.Message (Result));
   Jobs.Release (Store, Held, Result);
   Must ("release after graph change");
   S.Close (Store, Result);
   Must ("close downstream");
   Ada.Text_IO.Put_Line ("mandatory downstream builds, refusal, restart and supersession PASS");
end Check_Downstream;
