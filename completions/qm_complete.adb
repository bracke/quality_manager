with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Text_IO;

--  Bash complete -C supplies the command name, current word and previous word.
procedure QM_Complete is
   package CLI renames Ada.Command_Line;
   package D renames Ada.Directories;

   procedure Suggest (Prefix, Words : String) is
      First : Positive := Words'First;
   begin
      for I in Words'First .. Words'Last + 1 loop
         if I > Words'Last or else Words (I) = ' ' then
            if I - First >= Prefix'Length and then Words (First .. First + Prefix'Length - 1) = Prefix then
               Ada.Text_IO.Put_Line (Words (First .. I - 1));
            end if;
            First := I + 1;
         end if;
      end loop;
   end Suggest;

   procedure Files (Prefix : String) is
      Slash : constant Natural := Ada.Strings.Fixed.Index (Prefix, "/", Ada.Strings.Backward);
      Parent : constant String := Prefix (Prefix'First .. Slash);
      Leaf : constant String := Prefix (Slash + 1 .. Prefix'Last);
      procedure Match (Item : D.Directory_Entry_Type) is
         use type D.File_Kind;
         Name : constant String := D.Simple_Name (Item);
      begin
         if Name not in "." | ".." and then (Name (1) /= '.' or else Leaf'Length > 0)
           and then Name'Length >= Leaf'Length and then Name (1 .. Leaf'Length) = Leaf
           and then Ada.Strings.Fixed.Index (Name, [1 => ASCII.LF]) = 0
         then
            Ada.Text_IO.Put_Line (Parent & Name & (if D.Kind (Item) = D.Directory then "/" else ""));
         end if;
      end Match;
   begin
      D.Search ((if Parent = "" then "." else Parent), "*", Process => Match'Access);
   exception
      when D.Name_Error | D.Use_Error => null;
   end Files;
begin
   if CLI.Argument_Count /= 3 then
      CLI.Set_Exit_Status (CLI.Failure);
      return;
   end if;
   declare
      Word : constant String := CLI.Argument (2);
      Previous : constant String := CLI.Argument (3);
   begin
      if Previous = "--format" then
         Suggest (Word, "terminal json markdown");
      elsif Previous in "--config" | "campaign-create" | "approve" | "reject" then
         Files (Word);
      elsif Word'Length > 0 and then Word (1) = '-' then
         Suggest (Word, "--config --format --project --dry-run --once --help --version");
      else
         Suggest (Word, "doctor maintenance daemon status queue approvals history events recover "
                  & "reconcile-assessment campaign-create campaign-start campaign-pause campaign-resume "
                  & "campaign-reconcile release-create release-qualify release-export approve reject help version");
      end if;
   end;
end QM_Complete;
