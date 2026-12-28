#!/usr/bin/env bash
# Prepare the repository for the language server (sourcekit-lsp).
# Run this script in the swift-blocksds container, from any directory:
#
#   docker/ide-setup.sh          # all steps
#   docker/ide-setup.sh index    # only step 3, after an edit
#
# It does three things:
#   1. It compiles the NDS module to .build/ide/, with index data. The examples
#      import this module, and the index data gives "go to definition".
#   2. It writes compile_commands.json, with the compiler flags of each Swift
#      file. The flags come from "make ide-flags" (common/blocksds.mk).
#   3. It compiles the programs in IDE_PROJECTS, with index data. "Rename" and
#      "find all references" need this to find other files. The examples are not
#      in the index, because it takes too long.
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

# Read the flags and the sources of a program into ex_flags and ex_src.
read_program() {
    local flags sources
    # The first make in a new clone also prints the asset conversion, so take
    # only the last line.
    flags="$(make -s -C "$1" ide-flags IDE_DIR="$ide" 2>/dev/null | tail -n 1)" &&
        sources="$(make -s -C "$1" ide-sources 2>/dev/null)" || return 1
    read -r -a ex_flags <<< "$flags"
    read -r -a ex_src <<< "$sources"
}

# The index needs one object file for each source file. Whole-module
# optimization writes those only with an output file map and -num-threads.
# Arguments: the folder for the object files, then the source files.
output_file_map() {
    local obj="$1" f name
    shift
    printf '{\n'
    for f in "$@"; do
        name="${f#"$root"/}"
        printf '  "%s": {"object": "%s/%s.o"},\n' "$f" "$obj" "${name//\//_}"
    done
    printf '  "": {}\n}\n'
}

# A program with an error in the code keeps its old index.
index_program() {
    local dir="$1" name obj
    name="$(basename "$dir")"
    obj="$ide/obj-$name"
    mkdir -p "$obj"
    read_program "$dir" || return 0
    output_file_map "$obj" "${ex_src[@]}" > "$obj/output-file-map.json"
    (cd "$dir" && nice swiftc "${ex_flags[@]}" -module-name main \
        -index-store-path "$index" "${ex_src[@]}" -suppress-warnings -num-threads 1 \
        -output-file-map "$obj/output-file-map.json" -c > "$obj/log" 2>&1) ||
        echo "no new index for $name, see $obj/log" >&2
}

index_programs() {
    local dir
    for dir in ${IDE_PROJECTS:-}; do
        dir="${dir%/}"
        [ -f "$dir/Makefile" ] || continue
        index_program "$dir" &
    done
    wait
}

if [ "${1:-}" = index ]; then
    index_programs
    exit
fi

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

echo "compiling the NDS module for the language server"
mkdir -p "$ide/obj"
output_file_map "$ide/obj" "${nds_src[@]}" > "$ide/output-file-map.json"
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
        if ! read_program "$dir"; then
            echo "skipped $(basename "$dir"): make ide-flags failed" >&2
            continue
        fi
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

index_programs
