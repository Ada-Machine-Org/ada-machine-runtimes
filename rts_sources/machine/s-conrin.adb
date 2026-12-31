--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

package body System.Console_Ring
  with SPARK_Mode
is
   procedure Lemma_Push (Write, Read : Offset; Size : Ring_Size) is null;
   procedure Lemma_Pop  (Write, Read : Offset; Size : Ring_Size) is null;
end System.Console_Ring;
