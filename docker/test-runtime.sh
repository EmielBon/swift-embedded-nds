#!/usr/bin/env bash
# Run the runtime tests (tests/runtime) in QEMU, inside docker.
#
#   docker/test-runtime.sh            # the optimization level of the make rules
#   docker/test-runtime.sh -Osize     # a different optimization level
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"

docker build -q -t swift-blocksds-qemu "$repo/tests/runtime" > /dev/null
exec docker run --rm -v "$repo":/work -w /work swift-blocksds-qemu tests/runtime/run.sh "$@"
