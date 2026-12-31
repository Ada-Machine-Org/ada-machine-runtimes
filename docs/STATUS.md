# What has been tested

*Built*: the runtime and the test programs compile and link. *Simulator*: they pass in the named simulator. *Board*: they pass on the hardware. Only the last makes a runtime ready for production; [boards/](../boards/) has the images for it.

| Runtime | Built | Simulator | Board |
|---|---|---|---|
| `light_avr` | all 203 chips | `tools/avr_sim.py`, all chips. QEMU: ATmega168, 328P, 1280, 2560. simavr: 33 more or the same | [Uno](#on-boards), ATmega328P only |
| `light_tasking_avr` | all 40 chips | `tools/avr_sim.py`, all chips. QEMU: ATmega1280, 2560. simavr: ATmega128, 128RFA1, 128RFR2, 644, 644P, 1281, 1284, 1284P | no |

## On boards

All images of [boards/](../boards/) for this board have passed, on 2026-12-30. One board was used, with the default settings of its file in `boards/`; other settings, clocks and memory sizes have not run.

| Board | Images | Built from | How the result was read |
|---|---|---|---|
| Arduino Uno | 4: `light` | [`adbf57d` of ada-machine](https://github.com/Ada-Machine-Org/ada-machine/commit/adbf57dbf94c55a367124476da9b7573fc98ec45) | LED |

- **Counter-check**: an image with a wrong initial value makes the LED show check 1.
- **Not run on any board**: the fault handler tests, and the images `contracts_*`, which are newer than this run. The images ran only until their result was read, most of them for less than a minute.
