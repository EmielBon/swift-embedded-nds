#!/usr/bin/env bash
# Prepare the repository for the language server (sourcekit-lsp).
# Run this script in the swift-blocksds container, from any directory:
#
#   docker/ide-setup.sh
#
# It does two things:
#   1. It compiles the NDS module to .build/ide/, with index data. The examples
#      import this module, and the index data gives "go to definition".
#   2. It writes compile_commands.json, with the compiler flags of each Swift
#      file. The flags come from "make ide-flags" (common/blocksds.mk).
#
# Run it again after you change Sources/NDS, add an example, or add an asset.
#
# A workspace that contains this repository can use the script too:
#   IDE_ROOT      the folder that gets compile_commands.json and .build/ide
#                 (default: this repository)
#   IDE_PROJECTS  more program folders, each with a Makefile that includes
#                 common/common.mk (default: none)
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
root="${IDE_ROOT:-$repo}"
ide="$root/.build/ide"
index="$ide/index"
out="$root/compile_commands.json"
mkdir -p "$ide"

# Print one compile_commands.json entry. Arguments: directory, file, then the
# compiler arguments. The paths in this repository have no characters that
# need a JSON escape, except the backslash and the quote.
first=1
entry() {
    local dir="$1" file="$2" arg sep=""
    shift 2
    [ "$first" = 1 ] || printf ',\n'
    first=0
    printf '  {"directory": "%s", "file": "%s", "arguments": [' "$dir" "$file"
    for arg in "$@"; do
        arg="${arg//\\/\\\\}"
        arg="${arg//\"/\\\"}"
        printf '%s"%s"' "$sep" "$arg"
        sep=", "
    done
    printf ']}'
}

# The flags of an example without assets are the base flags of the NDS module.
base_dir="$repo/examples/hello_world"
read -r -a base_flags <<< "$(make -s -C "$base_dir" ide-flags IDE_DIR="$ide")"
nds_src=("$repo"/Sources/NDS/*.swift)
nds_cmd=(swiftc "${base_flags[@]}" -module-name NDS -parse-as-library
         -index-store-path "$index" "${nds_src[@]}")

# The index needs one object file for each source file. Whole-module
# optimization writes those only with an output file map and -num-threads.
echo "compiling the NDS module for the language server"
mkdir -p "$ide/obj"
{
    printf '{\n'
    for f in "${nds_src[@]}"; do
        printf '  "%s": {"object": "%s/obj/%s.o"},\n' "$f" "$ide" "$(basename "$f" .swift)"
    done
    printf '  "": {}\n}\n'
} > "$ide/output-file-map.json"
(cd "$base_dir" && "${nds_cmd[@]}" -suppress-warnings -num-threads 1 \
    -output-file-map "$ide/output-file-map.json" -emit-module \
    -emit-module-path "$ide/NDS.swiftmodule" -c)

{
    printf '[\n'
    for f in "${nds_src[@]}"; do
        entry "$base_dir" "$f" "${nds_cmd[@]}"
    done
    # shellcheck disable=SC2086  # IDE_PROJECTS is a list of folders
    for dir in "$repo"/examples/*/ ${IDE_PROJECTS:-}; do
        dir="${dir%/}"
        [ -f "$dir/Makefile" ] || continue
        if ! flags="$(make -s -C "$dir" ide-flags IDE_DIR="$ide" 2>/dev/null)" ||
           ! sources="$(make -s -C "$dir" ide-sources 2>/dev/null)"; then
            echo "skipped $(basename "$dir"): make ide-flags failed" >&2
            continue
        fi
        read -r -a ex_flags <<< "$flags"
        read -r -a ex_src <<< "$sources"
        # All files of a program compile as one module, so each entry has the
        # full list of sources.
        for f in "${ex_src[@]}"; do
            entry "$dir" "$f" swiftc "${ex_flags[@]}" -module-name main \
                -index-store-path "$index" "${ex_src[@]}"
        done
    done
    printf '\n]\n'
} > "$out.tmp"
mv "$out.tmp" "$out"
echo "wrote $out"
