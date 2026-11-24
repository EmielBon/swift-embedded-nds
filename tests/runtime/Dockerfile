# The swift-blocksds image with a CPU emulator, for the runtime tests.
# docker/test-runtime.sh builds this image.
FROM swift-blocksds
RUN apt-get update \
 && apt-get install -y --no-install-recommends qemu-system-arm gdb-multiarch \
 && rm -rf /var/lib/apt/lists/*
