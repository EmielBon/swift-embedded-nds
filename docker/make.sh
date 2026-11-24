#!/usr/bin/env bash
# Build one example (a folder in examples/) inside the swift-blocksds docker image.
#
#   docker/make.sh hello_world          # build examples/hello_world/hello_world.nds
#   docker/make.sh hello_world clean    # pass extra arguments to make
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
example="${1:?usage: docker/make.sh <example> [make arguments]}"
shift

exec docker run --rm -v "$repo":/work -w "/work/examples/$example" swift-blocksds make "$@"
