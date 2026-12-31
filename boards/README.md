# Tests on a board

The programs of `tests/`, built for a board, with the result on its LED. A runtime counts as ready for production only when they have passed on the hardware ([../docs/STATUS.md](../docs/STATUS.md)).

```bash
tools/board.py uno
```

writes the images and a sheet, `README.md`, to `out/boards/uno/`: how to flash them, what the LED has to show, and what to report. CI builds the images of all boards too (artifact `boards` of the workflow *runtimes*).

A new board is one file here; `tools/board.py` explains the keys. Where the LED is on another pin, or the chip has another size, a copy of the file for a similar board is the quickest way.
