# Proving an application against a runtime

GNATprove is a tool that proves properties of Ada code in the SPARK subset. It sees only the specifications of a runtime, not the bodies. So what you can prove depends on the contracts in these specifications, for example preconditions and postconditions.

This page tells you how to run GNATprove, what the contracts say, how well they are checked, and what GNATprove does not know.

## Running GNATprove

1. In the project file of your application, use [the packages from `Target_Options`](../README.md#use-a-runtime).
2. Put the compiler of the runtime in the `PATH`.
3. Run GNATprove in your project:

```sh
alr exec -- gnatprove -P blinky.gpr --level=1
```

`Target_Options` gives GNATprove the sizes and alignments of the types on the chip. They are in the file `ada_target_properties` in the crate of the runtime. Without this file, GNATprove uses the sizes of your computer. For an AVR it would then assume an `Integer` of 32 bits. But on the chip an `Integer` has 16 bits, and a calculation can overflow. If your project does not rename `Target_Options.Builder`, name the file yourself: put `-gnateT=` and the path of the file in the global compilation switches of your project.

A proof is valid only for the profile and the settings that you used. For example, `Ada.Real_Time.Tick` is 1/65_536 s on an nRF52. A sum that is exact with one clock rate is rounded with another.

## What the contracts say

In this table, *effects* means which data a subprogram reads and writes.

| Units | Contracts |
|---|---|
| `Ada.Text_IO`, `GNAT.IO`, `System.Text_IO`, `Console_FIFO` | effects; limits of what is in the buffers; writing always ends; `Get` may wait for ever |
| `System.Machine_Reset`, `System.Chip_Reset`, `System.Clock_Status` and the units for the clocks | effects; which results the set-up of a clock can have |
| `System.Heap` | alignment; no wrap-around at the end of an object; what `Release` refuses |
| `Ada.Real_Time`, `Ada.Execution_Time` and its children | `Clock` is between 0 and 285 years, so `Clock + Period` needs no check of its own; the exact results of the operators, `Split` and `Time_Of` of `CPU_Time` |
| `Ada.Task_Identification`, `Ada.Synchronous_Task_Control`, `System.Multiprocessors`, `GNAT.Bounded_Buffers`, `GNAT.Semaphores` | effects; `Current_Task` is never null; how full a buffer is |
| `Ada.Strings.Fixed`, `.Search`, `.Bounded`, `.Unbounded`, `.Maps`, `Ada.Characters.Handling`, `.Conversions` | contents, bounds and index of each result; exactly when `Length_Error` is raised |
| `Ada.Strings.Wide_Fixed`, `.Wide_Wide_Fixed`, `Ada.Strings.UTF_Encoding` and its children, `Ada.Wide_Characters.Handling` | bounds and lengths; contents where a short contract can say it |
| `Ada.Calendar` | `Split` and `Time_Of` are inverses, and so are `+` and `-`; the order of times |
| `Interfaces.C`, `Interfaces.C.Strings`, `Interfaces.Fortran`, `System.Byte_Swapping` | exact contents, bounds and position of the nul |
| `Ada.Numerics.Elementary_Functions`, `.Long_Elementary_Functions` | domain, sign, range, exact values; the accuracy of `Sqrt` |
| `Ada.Numerics.Real_Arrays`, `.Complex_Arrays`, `.Complex_Types` and the `Long_` ones | bounds; elements where no operation can overflow; the order of eigenvalues |
| `Ada.Numerics.Discrete_Random`, `.Float_Random` | the range of the results |
| `Ada.Containers.Generic_Array_Sort`, `.Generic_Constrained_Array_Sort` | the result is sorted and has the elements of the argument |
| `GNAT.CRC32`, `GNAT.MD5`, `.SHA1`, `.SHA224` … | the CRC, defined by its polynomial; the characters of a digest |

The contracts are not compiled into the runtime, so they need no memory and no time. They are also not checked at run time, even in the build with checks: `Assertion_Policy` ignores them in these units.

## How far they are checked

There are three kinds of checks, from strong to weak:

- **Proved.** The body is in SPARK, and GNATprove has proved that it fulfils the contract. [`proof/projects.toml`](../proof/projects.toml) lists these units. [`proof/unproved.txt`](../proof/unproved.txt) lists the checks that are not proved yet. CI repeats the proofs.
- **Tested.** The body is not in SPARK. Tests have compared the contract with the results of the body, for small types with every value. In the simulators, `tests/contracts_*` do this.
- **By inspection.** These contracts are neither proved nor tested, only checked by reading the code. They are `Global` and `Always_Terminates` of bodies that are not in SPARK: nothing executes these contracts. One physical argument is also of this kind: no clock counts for 285 years without a reset.

[`proof_clients/`](../proof_clients) has small applications that need the contracts. CI proves each of them with one or more runtimes, in the same way as you prove your application.

## What GNATprove does not know

These limits are in GNATprove itself. A contract cannot repair them:

- **Difference of addresses.** For `System.Storage_Elements."-" (Left, Right : Address)`, GNATprove assumes that the result is never negative. The real result is negative if `Left < Right`. So GNATprove can prove something false. Compare the addresses first. `mod` of an address is right only for a positive divisor.
- **`Shift_Right_Arithmetic`** of `Unsigned_8` and `Unsigned_16`, if you shift by the size of the type or more: GNATprove assumes 0. The real result has all bits set if the top bit was set.
- **`System.Address_To_Access_Conversions.To_Pointer`**: GNATprove assumes that nothing else refers to the object behind this pointer. Call it only once for an address, and do not switch off the warning about it.
- **`'Image` and `'Value`** have no contracts that GNATprove would read.
- **Floating point.** GNATprove assumes that every result is finite. Where a result could be too large, the functions, vectors and matrices have preconditions, as far as a precondition can say that. `Solve` and `Inverse` raise `Constraint_Error` for a singular matrix.
- **Instances of `Ada.Numerics.Generic_Elementary_Functions`** get the rules of GNATprove, not our contracts. Use `Ada.Numerics.Elementary_Functions` and `.Long_Elementary_Functions`.

Some subprograms can raise an exception that only a comment mentions, because a precondition would be as long as the body. They are:

- the decoders of `Ada.Strings.UTF_Encoding`, for input that is not valid
- `+` and `-` of `Ada.Calendar` outside the years 1901 to 2099, and `Time_Of` with 86_400.0 seconds on the last day
- the procedures of `Ada.Strings.Wide_Fixed` and `.Wide_Wide_Fixed` that raise `Length_Error`
- `GNAT.Semaphores.Counting_Semaphore.Release`, when the count is `Natural'Last`
- `Ada.Containers.Generic_Constrained_Array_Sort`, compiled with checks, for an index type with values from 2 ** 63

You may notice these points in your application:

- `Interfaces.C.Strings.Value` has a precondition if the result is a `String`: the length must fit into a `Natural`.
- `Interfaces.Fortran.To_Fortran` and `.To_Ada` may leave the rest of the target uninitialized (`Relaxed_Initialization`), like those of `Interfaces.C`. Declare your variable with `Relaxed_Initialization` too.
- `Ada.Text_IO.Get` waits for input. So a subprogram that calls it is not `Always_Terminates`.
- Sine, cosine and tangent lose accuracy for large arguments, but the contracts still hold. For `Float`, the error is below 1.0E-6 up to 2.0 ** 16, and from about 2.0 ** 25 no accuracy is left. For `Long_Float`, this happens between 2.0 ** 29 and 2.0 ** 54.
