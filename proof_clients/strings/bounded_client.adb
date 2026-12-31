--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Ada.Strings.Maps;

package body Bounded_Client with SPARK_Mode is

   function First (Name : Bounded_String) return Character is
     (Element (Name, 1));

   function Middle (Name : Bounded_String) return String is
     (Slice (Name, 2, 5));

   function Dots (Name : Bounded_String) return Natural is
     (Count (Name, Ada.Strings.Maps.To_Set ('.')));

end Bounded_Client;
