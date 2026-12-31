# Proving an application against a runtime

GNATprove sees only the specification of a runtime unit, so what an application can prove depends on the contracts there. This page says what they promise, how far each promise has been checked, and what GNATprove does not know.

## Running GNATprove

GNATprove runs in the project of the application, with [the packages it takes from `Target_Options`](../README.md#using-one) and the compiler of the runtime in the `PATH`:

```sh
alr exec -- gnatprove -P blinky.gpr --level=1
```

`Target_Options` hands it the sizes and alignments of the chip's types (`ada_target_properties` in the crate of the runtime). Without them GNATprove calculates with those of the computer it runs on: on an AVR it would take an `Integer` of 32 bits for granted, where 16-bit arithmetic overflows. A project that does not rename `Target_Options.Builder` has to name the file itself, with `-gnateT=` in its global compilation switches.

A proof is valid for the settings it ran with. `Ada.Real_Time.Tick`, for example, is 1/65_536 s on an nRF52, and a sum that is exact with one clock rate is rounded with another.

## What the contracts say

The table is for the runtimes of all chips. `System.Chip_Reset`, `System.Clock_Status` and the units for the clocks, and those that only the profile `embedded` has, come with the first family that needs them.

| Units | Contracts |
|---|---|
| `Ada.Text_IO`, `GNAT.IO`, `System.Text_IO`, `Console_FIFO` | effects, limits of what is in the buffers, that writing always ends, and that `Get` may wait for ever |
| `System.Machine_Reset`, `System.Chip_Reset`, `System.Clock_Status` and the units for the clocks | effects; which results a set-up can have |
| `System.Heap` | alignment, no wrap-around at the end of an object, what `Release` refuses |
| `Ada.Real_Time`, `Ada.Execution_Time` and its children | `Clock` is between 0 and 285 years, so `Clock + Period` needs no check of its own; operators, `Split` and `Time_Of` of `CPU_Time` exactly |
| `Ada.Task_Identification`, `Ada.Synchronous_Task_Control`, `System.Multiprocessors`, `GNAT.Bounded_Buffers`, `GNAT.Semaphores` | effects; `Current_Task` is never null; the filling of a buffer |
| `Ada.Strings.Fixed`, `.Search`, `.Bounded`, `.Unbounded`, `.Maps`, `Ada.Characters.Handling`, `.Conversions` | contents, bounds and index of each result; when exactly `Length_Error` is raised |
| `Ada.Strings.Wide_Fixed`, `.Wide_Wide_Fixed`, `Ada.Strings.UTF_Encoding` and its children, `Ada.Wide_Characters.Handling` | bounds and lengths; contents where that can be said briefly |
| `Ada.Calendar` | `Split` and `Time_Of` are inverses, and so are `+` and `-`; the order of times |
| `Interfaces.C`, `Interfaces.C.Strings`, `Interfaces.Fortran`, `System.Byte_Swapping` | contents, bounds and the position of the nul, exactly |
| `Ada.Numerics.Elementary_Functions`, `.Long_Elementary_Functions` | domain, sign, range, exact values; the accuracy of `Sqrt` |
| `Ada.Numerics.Real_Arrays`, `.Complex_Arrays`, `.Complex_Types` and the `Long_` ones | bounds; elements where no operation can overflow; the order of eigenvalues |
| `Ada.Numerics.Discrete_Random`, `.Float_Random` | the range of the results |
| `Ada.Containers.Generic_Array_Sort`, `.Generic_Constrained_Array_Sort` | the result is sorted and has the elements of the argument |
| `GNAT.CRC32`, `GNAT.MD5`, `.SHA1`, `.SHA224` … | the CRC, defined by its polynomial; the characters of a digest |

Contracts are not compiled into the runtime and cost no code. They are not checked at run time either, even in the build with checks: `Assertion_Policy` ignores them in these units.

## How far they are checked

Three kinds, from strong to weak:

- **Proved.** The body is in SPARK and GNATprove has proved it against the contract. [`proof/projects.toml`](../proof/projects.toml) lists these units, [`proof/unproved.txt`](../proof/unproved.txt) the checks that are open. CI repeats the proofs.
- **Tested.** The body is not in SPARK. The contract has been compared with the results of the body, for small types with every value, and in the simulators by `tests/contracts_*`.
- **By inspection.** `Global` and `Always_Terminates` of bodies that are not in SPARK: nothing executes them. The same goes for one physical argument: no clock counts for 285 years without a reset.

[`proof_clients/`](../proof_clients) has small applications that need the contracts. CI proves each with one runtime or more, the way an application is proved.

## What GNATprove does not know

Of GNATprove itself; a contract cannot repair these:

- **Difference of addresses.** For `System.Storage_Elements."-" (Left, Right : Address)` it takes a result that is never negative, but the real one is negative if `Left < Right`. Something false can be proved with it: compare the addresses first. `mod` of an address is right only for a positive divisor.
- **`Shift_Right_Arithmetic`** of `Unsigned_8` and `Unsigned_16` by the size or more: it takes 0, the result has all bits set if the top bit was.
- **`System.Address_To_Access_Conversions.To_Pointer`** gives a pointer that nothing else designates, as far as GNATprove knows. Call it once for an address, and keep the warning about it.
- **`'Image` and `'Value`** have no contracts that it would read.
- **Floating point.** It takes every result to be finite. The functions, vectors and matrices have preconditions where the result could be too large, as far as a precondition can say that. `Solve` and `Inverse` raise `Constraint_Error` for a singular matrix.
- **Instances of `Ada.Numerics.Generic_Elementary_Functions`** get its own rules, not our contracts. Use `Ada.Numerics.Elementary_Functions` and `.Long_Elementary_Functions`.

Exceptions that are only in the comments, because a precondition would be as long as the body:

- the decoders of `Ada.Strings.UTF_Encoding` for input that is not valid,
- `+` and `-` of `Ada.Calendar` beyond the years 1901 to 2099, and `Time_Of` with 86_400.0 seconds on the last day,
- the procedures of `Ada.Strings.Wide_Fixed` and `.Wide_Wide_Fixed` that raise `Length_Error`,
- `GNAT.Semaphores.Counting_Semaphore.Release` when the count is `Natural'Last`,
- `Ada.Containers.Generic_Constrained_Array_Sort`, compiled with checks, for an index type with values from 2 ** 63.

What an application may notice:

- `Interfaces.C.Strings.Value` has the precondition that the length fits into a `Natural` if the result is a `String`.
- `Interfaces.Fortran.To_Fortran` and `.To_Ada`, like those of `Interfaces.C`, may leave the rest of the target uninitialized (`Relaxed_Initialization`): declare the variable that way, too.
- `Ada.Text_IO.Get` waits for input, so a subprogram that calls it is not `Always_Terminates`.
- The sine, cosine and tangent lose accuracy for large arguments, though the contracts hold: for `Float` the error is below 1.0E-6 up to 2.0 ** 16, and there is nothing left of it from about 2.0 ** 25; for `Long_Float` that happens between 2.0 ** 29 and 2.0 ** 54.
