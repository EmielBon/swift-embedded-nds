# BlocksDS (slim) + an Embedded Swift nightly snapshot, for building the Swift
# NDS examples without devkitPro.
#
#   docker build -t swift-blocksds docker/
#
# Stage 1 downloads the full Linux toolchain; stage 2 keeps only the parts the
# DS build uses.
ARG BLOCKSDS_IMAGE=skylyrac/blocksds:slim-latest

FROM ${BLOCKSDS_IMAGE} AS swift-full
ARG SWIFT_SNAPSHOT=swift-DEVELOPMENT-SNAPSHOT-2026-11-01-a
RUN mkdir -p /opt/swift \
 && curl -fsSL "https://download.swift.org/development/ubuntu2404-aarch64/${SWIFT_SNAPSHOT}/${SWIFT_SNAPSHOT}-ubuntu24.04-aarch64.tar.gz" \
  | tar -xz -C /opt/swift --strip-components=1

# Keep the compiler driver, the frontend, their runtime libraries, the clang
# builtin headers, and the armv5te (ARM946E-S) Embedded standard library.
# Also keep the language server for editors (sourcekit-lsp for Swift, clangd
# for C) and the libraries it loads.
# Drop LLDB, SwiftPM, the static Linux SDK and all other Embedded targets.
RUN set -eux; \
    src=/opt/swift/usr; dst=/opt/swift-slim/usr; \
    mkdir -p $dst/bin $dst/lib/swift/embedded; \
    cp -a $src/bin/swift-driver $src/bin/swift-frontend $src/bin/swiftc $src/bin/swift $dst/bin/; \
    cp -a $src/bin/sourcekit-lsp $src/bin/clangd $dst/bin/; \
    cp -a $src/lib/libsourcekitdInProc.so $src/lib/libIndexStore.so* \
          $src/lib/libswiftDemangle.so $src/lib/libSwiftSourceKit*.so $dst/lib/; \
    cp -a $src/lib/clang $dst/lib/; \
    for d in linux host shims clang; do cp -a $src/lib/swift/$d $dst/lib/swift/; done; \
    cp -a $src/lib/swift/embedded/armv5te-none-none-eabi $dst/lib/swift/embedded/; \
    for m in $src/lib/swift/embedded/*.swiftmodule; do \
        ls $m/armv5te-none-none-eabi.* >/dev/null 2>&1 || continue; \
        mkdir -p $dst/lib/swift/embedded/$(basename $m); \
        cp -a $m/armv5te-none-none-eabi.* $dst/lib/swift/embedded/$(basename $m)/; \
    done

FROM ${BLOCKSDS_IMAGE}
RUN apt-get update \
 && apt-get install -y --no-install-recommends libedit2 libncurses6 libsqlite3-0 libuuid1 libxml2 zlib1g \
 && rm -rf /var/lib/apt/lists/*
COPY --from=swift-full /opt/swift-slim /opt/swift
ENV PATH=/opt/swift/usr/bin:$PATH
WORKDIR /work
