#!/usr/bin/env bash
# Build the runtime tests for armv5te and run them in QEMU. Run this script in
# the swift-blocksds-qemu container (see docker/test-runtime.sh).
#
#   tests/runtime/run.sh            # the optimization level of the make rules
#   tests/runtime/run.sh -Osize     # a different optimization level
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
build="$here/build"
mkdir -p "$build"

optimization="${1:-$(make -s -C "$repo/examples/hello_world" print-swift-opt)}"

prefix=/opt/wonderful/toolchain/gcc-arm-none-eabi/bin/arm-none-eabi-
swift_bin="$(dirname "$(realpath "$(command -v swiftc)")")"
embedded="$swift_bin/../lib/swift/embedded/armv5te-none-none-eabi"
arch=(-mcpu=arm946e-s+nofp -mthumb)

echo "runtime tests with $optimization"
swiftc -target armv5te-none-none-eabi -enable-experimental-feature Embedded -wmo "$optimization" \
    -Xcc -march=armv5te -Xcc -mfloat-abi=soft -suppress-warnings \
    -c "$here/strings.swift" -o "$build/test.o"
"${prefix}gcc" "${arch[@]}" -c "$here/start.S" -o "$build/start.o"
"${prefix}gcc" "${arch[@]}" -O1 -ffreestanding -c "$here/support.c" -o "$build/support.o"
"${prefix}gcc" "${arch[@]}" -nostartfiles -T "$here/link.ld" \
    "$build/start.o" "$build/support.o" "$build/test.o" \
    -Wl,--start-group -L"$embedded" -lswiftEmbeddedPlatformPOSIX -lc -lgcc -Wl,--end-group \
    -Wl,--no-enum-size-warning -Wl,--no-warn-execstack -Wl,--no-warn-rwx-segments -o "$build/test.elf"

# A test that corrupts memory can hang, thus the time limit. The exit status
# of a time-out is not an error here: the missing last line is the failure.
output="$build/output.txt"
timeout 30 qemu-system-arm -M versatilepb -cpu arm946 -m 64 -audio none -nographic \
    -monitor none -serial none -semihosting-config enable=on,target=native \
    -kernel "$build/test.elf" > "$output" 2>&1 || true

# The output of a failed test can have bytes that are not text.
grep -a -v '^qemu-system-arm: terminating' "$output" || true
# The check for FAIL lines doesn't rely on the summary line of the program,
# because a defect of the compiler can also damage the failure count.
if grep -a -q '^FAIL' "$output" || [[ "$(tail -n 1 "$output")" != "all tests passed" ]]; then
    echo "runtime tests FAILED" >&2
    exit 1
fi
