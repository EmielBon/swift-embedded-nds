# Runtime tests

These tests run Embedded Swift code for the CPU type of the Nintendo DS
(armv5te) in QEMU. They test the Swift compiler and its standard library, not
libnds and not the DS hardware. The program prints to the terminal, so no
screen is necessary.

Run them from the host:

    docker/test-runtime.sh

The tests use the optimization level of the make rules (`SWIFT_OPT` in
`common/blocksds.mk`). To see the known defect of `-Osize`:

    docker/test-runtime.sh -Osize

## Files

| File | Content |
|---|---|
| `strings.swift` | The tests |
| `start.S` | Vector table, start code, and output through QEMU semihosting |
| `support.c` | `putchar`, a bump allocator, and stand-ins for functions of libnds |
| `link.ld` | Memory layout for the QEMU machine `versatilepb` |
| `run.sh` | Builds and runs the tests in the container |

A Swift trap shows as `TRAP (undefined instruction), lr=<address>`. Find the
function with `arm-none-eabi-nm -n build/test.elf`.
