# Tests on a board

Here you build the programs of `tests/` for a real board. Its LED shows the result. A runtime is ready for production only when these programs have passed on the hardware. [../docs/STATUS.md](../docs/STATUS.md) says for which runtimes this is true.

For example, for the Arduino Uno:

```bash
tools/board.py uno
```

This writes the images and a `README.md` to `out/boards/uno/`. The `README.md` says how to flash the images, what the LED has to show, and what to report. CI also builds the images of all boards: artifact `boards` of the workflow *runtimes*.

To add a board, write one file in this directory. `tools/board.py` explains the keys. The quickest way is to copy the file of a similar board and to change what differs, for example the pin of the LED or the size of the chip.
