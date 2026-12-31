with Ada.Unchecked_Deallocation;
with Checks; use Checks;

procedure Heap_Error_Test is

   type Bytes is array (Positive range <>) of Character;
   type Bytes_Access is access Bytes;
   procedure Free is new Ada.Unchecked_Deallocation (Bytes, Bytes_Access);

   procedure Take (Size : Positive; Raised : out Boolean) with No_Inline;
   procedure Take (Size : Positive; Raised : out Boolean) is
      Item : Bytes_Access;
   begin
      Raised := False;
      Item := new Bytes (1 .. Size);
      Item (Size) := 'x';
   exception
      when Storage_Error =>
         Raised := True;
   end Take;

   procedure Free_Twice (Raised : out Boolean) with No_Inline;
   procedure Free_Twice (Raised : out Boolean) is
      One : Bytes_Access := new Bytes (1 .. 10);
      Two : Bytes_Access := One;
   begin
      Raised := False;
      Free (One);
      Free (Two);
   exception
      when Program_Error =>
         Raised := True;
   end Free_Twice;

   Raised : Boolean;
begin
   Take (2 ** 27, Raised);
   Check (Raised, "Storage_Error of new");
   Free_Twice (Raised);
   Check (Raised, "Program_Error of Unchecked_Deallocation");
   Finish;
end Heap_Error_Test;
