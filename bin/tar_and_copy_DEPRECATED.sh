#!/usr/bin/env bash
# DEPRECATED: do not use. Known bugs: an interrupted tar is skipped as "done" on re-run,
# loose-file copies are not verified, and the last line is a syntax error.
# Use bin/tar_and_copy.sh instead.
set -euo pipefail
shopt -s dotglob  # Ensures hidden files/directories are matched by *

SRC="/emlode18_pool1/emlode18_tank1"
DST="/n/data3_vast/hms/neurobio/htem/cold_staging/emlode18_tank1_tar"

mkdir -p "$DST"

for path in "$SRC"/*; do
    [ -e "$path" ] || continue
    name="$(basename "$path")"

    if [ -d "$path" ]; then
        echo "----------------------------------------"

        # SKIP GUARD: Check if the tar already exists in the destination
        if [[ -f "$DST/$name.tar" && -f "$DST/$name.tar.sha256" ]]; then
            echo "Skipping $name"
            continue
        fi

        echo "Processing directory: $name"

        # Stream tar directly through tee into sha256sum
        # Data is read from SRC once and written to DST once.
        tar cf - -C "$SRC" "$name" | tee "$DST/$name.tar" | sha256sum | awk -v fn="$name.tar" '{print $1 "  " fn}' > "$DST/$name.tar.sha256"

        echo "Success: $name.tar created and hashed."

    elif [ -f "$path" ]; then
        echo "----------------------------------------"

        # SKIP GUARD: Check if the standalone file already exists in the destination
        if [ -f "$DST/$name" ]; then
            echo "Skipping file $name: already exists in destination."
            continue
        fi

        echo "Copying file: $name"
        cp -a "$path" "$DST/$name"
        ( cd "$DST" && sha256sum "$name" > "$name.sha256" )
    else
        echo "Skipping non-regular item: $path"
    fi
done

echo "----------------------------------------