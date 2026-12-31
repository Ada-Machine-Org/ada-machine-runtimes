--  Signal: shows the result of a test without a debug probe. tests/signal_none
--  does nothing, tests/signal_led uses the LED of a board (tools/board.py).

package Signal is

   procedure Started;
   --  LED on

   procedure Finished (First_Bad : Natural);
   --  Does not return if there is an LED. 0: everything is good, the LED is on
   --  for half a second and off for half a second. N: check number N was the
   --  first that failed; N short flashes, then a pause.

end Signal;
