#!/usr/bin/env bash
#
# tar_and_copy.sh - tar each top-level folder of SRC on the fly into DST.
#
# For every top-level item in SRC:
#   directory -> DST/<name>.tar  + DST/<name>.tar.sha256
#   file      -> DST/<name>      + DST/<name>.sha256
#   symlink   -> copied as a symlink (not followed, not hashed)
#
# Output is written under a ".partial" name and renamed only after the whole
# step has succeeded, so an interrupted or failed item is never mistaken for a
# finished one. Re-running the script skips finished items and redoes the rest.
#
# The .sha256 files use sha256sum's format, so later (e.g. after the move to
# cold storage) you can check everything with:
#   cd DST && shopt -s dotglob && sha256sum -c *.sha256    (dotglob: include hidden names)
#
# Usage:
#   tar_and_copy.sh [--verify] SRC DST
#
#   --verify   after writing each tar, read it back: re-hash it and compare
#              its contents to SRC with `tar --compare`. Reads every tar
#              twice more, so it is slower, but it checks the tar against
#              the source and not only against itself.
#
# Example:
#   tar_and_copy.sh --verify /emlode18_pool1/emlode18_tank1 \
#       /n/data3_vast/hms/neurobio/htem/cold_staging/emlode18_tank1_tar \
#       2>&1 | tee tar_and_copy_$(date +%F).log
#
# Exit status is 0 only if every item finished (or was already done).

set -uo pipefail
shopt -s dotglob nullglob   # include hidden entries; empty SRC -> no iterations

usage() { sed -n '2,/^$/s/^# \{0,1\}//p' "$0"; exit "${1:-0}"; }

VERIFY=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --verify) VERIFY=1; shift ;;
        -h|--help) usage 0 ;;
        --) shift; break ;;
        -*) echo "Unknown option: $1" >&2; usage 2 ;;
        *) break ;;
    esac
done
[[ $# -eq 2 ]] || usage 2

SRC="$(realpath -e "$1")" || { echo "ERROR: source not found: $1" >&2; exit 2; }
[[ -d "$SRC" ]] || { echo "ERROR: source is not a directory: $SRC" >&2; exit 2; }
mkdir -p "$2" || exit 2
DST="$(realpath -e "$2")"

case "$DST/" in
    "$SRC"/*) echo "ERROR: destination is inside the source: $DST" >&2; exit 2 ;;
esac
case "$SRC" in
    */.snapshot/*|*/.zfs/snapshot/*) ;;
    *) echo "WARNING: $SRC is not a snapshot. If anything is still writing to it," \
            "tar will fail on changed files and those items will be retried next run." >&2 ;;
esac

log() { echo "[$(date '+%F %T')] $*"; }

# Remove our own .partial files if we are interrupted mid-item.
CURRENT_PARTIALS=()
cleanup() { [[ ${#CURRENT_PARTIALS[@]} -gt 0 ]] && rm -f -- "${CURRENT_PARTIALS[@]}"; }
trap 'cleanup; log "Interrupted."; exit 130' INT TERM

tar_dir() {
    local name="$1"
    local tar="$DST/$name.tar"         sum="$DST/$name.tar.sha256"
    local tmp_tar="$tar.partial"       tmp_sum="$sum.partial"
    local hash check

    CURRENT_PARTIALS=("$tmp_tar" "$tmp_sum")
    rm -f -- "$tmp_tar" "$tmp_sum" "$sum"   # stale leftovers; .sha256 last-written means done

    # Read SRC once, write DST once, hash the stream on the way.
    # pipefail makes this fail if tar, tee (write error) or sha256sum fails.
    # Note: GNU tar exits non-zero for "file changed as we read it" -> treated as failure.
    hash="$(tar cf - -C "$SRC" -- "$name" | tee -- "$tmp_tar" | sha256sum)" \
        || { log "FAILED: tar of $name"; return 1; }
    hash="${hash%% *}"

    if [[ $VERIFY -eq 1 ]]; then
        log "Verifying $name.tar"
        check="$(sha256sum < "$tmp_tar")" || { log "FAILED: re-reading $name.tar"; return 1; }
        [[ "${check%% *}" == "$hash" ]] \
            || { log "FAILED: $name.tar on disk does not match what was written"; return 1; }
        tar --compare -f "$tmp_tar" -C "$SRC" \
            || { log "FAILED: $name.tar differs from source (see tar messages above)"; return 1; }
    fi

    printf '%s  %s\n' "$hash" "$name.tar" > "$tmp_sum" || return 1
    # Rename the tar first, the checksum last: the checksum's presence marks completion.
    mv -f -- "$tmp_tar" "$tar" && mv -f -- "$tmp_sum" "$sum" || return 1
    CURRENT_PARTIALS=()
}

copy_file() {
    local name="$1"
    local out="$DST/$name"         sum="$DST/$name.sha256"
    local tmp_out="$out.partial"   tmp_sum="$sum.partial"
    local src_hash dst_hash

    CURRENT_PARTIALS=("$tmp_out" "$tmp_sum")
    rm -f -- "$tmp_out" "$tmp_sum" "$sum"

    cp -a -- "$SRC/$name" "$tmp_out"           || { log "FAILED: copy of $name"; return 1; }
    src_hash="$(sha256sum < "$SRC/$name")"     || { log "FAILED: hashing source $name"; return 1; }
    dst_hash="$(sha256sum < "$tmp_out")"       || { log "FAILED: hashing copy of $name"; return 1; }
    [[ "${src_hash%% *}" == "${dst_hash%% *}" ]] \
        || { log "FAILED: copy of $name does not match source"; return 1; }

    printf '%s  %s\n' "${src_hash%% *}" "$name" > "$tmp_sum" || return 1
    mv -f -- "$tmp_out" "$out" && mv -f -- "$tmp_sum" "$sum" || return 1
    CURRENT_PARTIALS=()
}

log "Source:      $SRC"
log "Destination: $DST"
log "Verify:      $([[ $VERIFY -eq 1 ]] && echo yes || echo no)"

n_done=0 n_skip=0 n_fail=0
failed=()

for path in "$SRC"/*; do
    name="$(basename -- "$path")"
    echo "----------------------------------------"

    if [[ "$name" == ".snapshot" || "$name" == ".zfs" ]]; then
        log "Skipping storage snapshot directory: $name"; continue
    fi

    if [[ -L "$path" ]]; then
        if [[ -L "$DST/$name" ]]; then
            log "Skipping symlink $name: already copied"; n_skip=$((n_skip + 1)); continue
        fi
        log "Copying symlink $name -> $(readlink -- "$path") (target is NOT archived)"
        if cp -a -- "$path" "$DST/$name"; then n_done=$((n_done + 1))
        else log "FAILED: symlink $name"; n_fail=$((n_fail + 1)); failed+=("$name"); fi

    elif [[ -d "$path" ]]; then
        if [[ -f "$DST/$name.tar" && -s "$DST/$name.tar.sha256" ]]; then
            log "Skipping $name: already done"; n_skip=$((n_skip + 1)); continue
        fi
        log "Tarring directory: $name"
        if tar_dir "$name"; then
            log "Done: $name.tar"; n_done=$((n_done + 1))
        else
            cleanup; CURRENT_PARTIALS=()
            n_fail=$((n_fail + 1)); failed+=("$name")
        fi

    elif [[ -f "$path" ]]; then
        if [[ -f "$DST/$name" && -s "$DST/$name.sha256" ]]; then
            log "Skipping file $name: already done"; n_skip=$((n_skip + 1)); continue
        fi
        log "Copying file: $name"
        if copy_file "$name"; then
            log "Done: $name"; n_done=$((n_done + 1))
        else
            cleanup; CURRENT_PARTIALS=()
            n_fail=$((n_fail + 1)); failed+=("$name")
        fi

    else
        log "Skipping non-regular item: $path"
    fi
done

echo "----------------------------------------"
log "Finished. done=$n_done skipped=$n_skip failed=$n_fail"
if [[ $n_fail -gt 0 ]]; then
    log "Failed items (re-run the script to retry them):"
    printf '  %s\n' "${failed[@]}"
    exit 1
fi
