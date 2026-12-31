with AVR_Device;

package Serial is

   procedure Open;
   --  Switches the transmitter on, with 9600 baud at 16 MHz

   procedure Flush;
   --  Sends all text that waits in the buffer of Ada.Text_IO. Does not wait:
   --  the interrupt handler does the work.

private

   procedure Send_Next
     with Export, Convention => C,
          External_Name => AVR_Device.Vectors.USART_UDRE;
   pragma Machine_Attribute (Send_Next, "signal");
   --  The UART calls it when it can take the next character

end Serial;
