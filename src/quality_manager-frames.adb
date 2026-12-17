with Ada.Strings.Fixed;
package body Quality_Manager.Frames is
   use Ada.Strings.Unbounded;
   function Size (N : Natural) return String is (Ada.Strings.Fixed.Trim (N'Image, Ada.Strings.Both));

   procedure Put (Data : in out Text; Value : String) is
   begin
      Append (Data, Size (Value'Length) & ":");
      Append (Data, Value);
   end Put;

   function Take (Data : String; Cursor : in out Positive) return String is
      Start : constant Positive := Cursor;
      N : Natural := 0;
   begin
      while Cursor <= Data'Last and then Data (Cursor) in '0' .. '9' loop
         N := N * 10 + Character'Pos (Data (Cursor)) - Character'Pos ('0');
         Cursor := Cursor + 1;
      end loop;
      if Cursor > Data'Last or else Data (Cursor) /= ':' or else N > Data'Last - Cursor
        or else Data (Start .. Cursor - 1) /= Size (N)
      then raise Invalid; end if;
      Cursor := Cursor + N + 1;
      return Data (Cursor - N .. Cursor - 1);
   exception
      when Constraint_Error => raise Invalid;
   end Take;
end Quality_Manager.Frames;
