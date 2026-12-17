with Ada.Strings.Unbounded;

--  Canonical byte frames shared by the inventory and portfolio codecs.
package Quality_Manager.Frames is
   subtype Text is Ada.Strings.Unbounded.Unbounded_String;
   Invalid : exception;
   procedure Put (Data : in out Text; Value : String);
   function Take (Data : String; Cursor : in out Positive) return String;
   --  Consume one decimal length, colon and exact bytes. Reject alternate spellings.
end Quality_Manager.Frames;
