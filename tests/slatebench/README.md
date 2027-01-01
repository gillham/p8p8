# A benchmark for Slate

The same work (`benchbody.p8`: word and long arithmetic, numbers to text and
back, printing) timed on Slate and on the Commander X16 under its own ROM.

```
p8c -target slate -srcdirs tests/slatebench:tests/slatebench/slate -out build tests/slatebench/slate/bench.p8
p8c -target slate -D p8_slate_runtime=1 -srcdirs ... (the same)      # through the ROM's runtime library
p8c -target cx16 [-cpu 65816] -srcdirs tests/slatebench:tests/slatebench/cx16 -out build tests/slatebench/cx16/bench.p8
```

Each line is a test's name, the time it took, and a sum of its results, which
is the same on every machine.  The first line says how many units of time are
a second.  On Slate the time is the task's own processor time (the kernel's
count for its task slot, in units of 8.192 ms): the system's ticks would
include what other tasks used.  On the X16 it is jiffies.

`loop16` and `loop32` are the loops without the operation that the tests after
them add; `loop32` has a long multiplication of its own.  `print` and `chars`
write to the program's output, so they depend on where that goes.
