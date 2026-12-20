#!/usr/bin/env bash
#
# Safe batch renamer
#
# Features:
# - Dry-run mode
# - Zero-padded counters (auto or explicit width)
# - Sorting (name / version / time) and reverse order
# - Two-phase rename (to temporary names) to avoid collisions
# - Overwrite / skip controls
# - Custom output format using placeholders {name},{num},{ext},{orig_ext}
#
# Example:
#   rename.sh -n -w 3 img jpg
#     -> dry-run: img_001.jpg, img_002.jpg, ...
#
set -o errexit
set -o nounset
set -o pipefail

# Defaults
DRY_RUN=false
VERBOSE=false
OVERWRITE=false
SKIP_EXISTING=false
START=1
WIDTH=0          # 0 == auto
SORT='version'   # name | version | time
REVERSE=false
PATTERN=''
FORMAT='{name}_{num}.{ext}'

progname="$(basename "$0")"

usage() {
  cat <<EOF
Usage: $progname [OPTIONS] NEWNAME EXTENSION

Rename files matching a pattern to sequential names.

NEWNAME    base name to use for output files
EXTENSION  extension to use for output (drop leading dot if provided).
           Pass an empty string ("") or '.' to use each file's original extension
           (or no extension if '.' is used).

Options:
  -h, --help            Show this help
  -n, --dry-run         Print actions but do not perform any moves
  -v, --verbose         Print detailed actions
  -o, --overwrite       Overwrite existing target files
  -k, --skip-existing   Skip a file when its target already exists
  -s, --start N         Start counter at N (default 1)
  -w, --width N         Zero-pad counter to width N (default: auto)
  -p, --pattern GLOB    Glob pattern to select files (default: '*.<extension>')
  -S, --sort MODE       Sort files: name | version | time (default: version)
  -r, --reverse         Reverse the sort order
  -f, --format FORMAT   Output format using placeholders:
                        {name} = NEWNAME, {num} = sequence number (padded),
                        {ext} = EXTENSION (or original extension if empty),
                        {orig_ext} = original file's extension
                        Default: '{name}_{num}.{ext}'

Notes:
 - The script renames files in their current directory (keeps directory portion).
 - The script performs a two-phase rename (to temporary names then to final names)
   to avoid filename collisions when targets overlap with sources.
 - Filenames containing newlines are not fully supported.

Examples:
  $progname photo jpg                 # photo_001.jpg, photo_002.jpg, ...
  $progname -n -w 3 img png           # dry-run with 3-digit padding
  $progname -p "photos/*.jpg" new ""  # use original extensions, custom pattern
EOF
}

err() { printf '%s\n' "$*" >&2; }
die() { err "$*"; exit 1; }
info() {
  if [ "$VERBOSE" = true ]; then
    printf '%s\n' "$*"
  fi
}
drun() {
  if [ "$DRY_RUN" = true ]; then
    printf '%s\n' "$*"
  fi
}

# Simple argument parsing (supports long options)
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -n|--dry-run) DRY_RUN=true; shift ;;
    -v|--verbose) VERBOSE=true; shift ;;
    -o|--overwrite) OVERWRITE=true; shift ;;
    -k|--skip-existing) SKIP_EXISTING=true; shift ;;
    -s|--start)
      START="$2"; shift 2 ;;
    -w|--width)
      WIDTH="$2"; shift 2 ;;
    -p|--pattern)
      PATTERN="$2"; shift 2 ;;
    -S|--sort)
      SORT="$2"
      case "$SORT" in name|version|time) ;; *) die "Invalid sort mode: $SORT" ;; esac
      shift 2 ;;
    -r|--reverse) REVERSE=true; shift ;;
    -f|--format) FORMAT="$2"; shift 2 ;;
    --) shift; break ;;
    -*)
      die "Unknown option: $1" ;;
    *) break ;;
  esac
done

# Require NEWNAME and EXTENSION positional args
if [[ $# -lt 2 ]]; then
  die "NEWNAME and EXTENSION are required. Use -h for help."
fi

NEWNAME="$1"
EXTENSION="$2"
shift 2

# Normalize extension:
# - if EXTENSION is '.' => use no extension for output
# - if EXTENSION is empty string => use each file's original extension
USE_ORIG_EXT=false
USE_EMPTY_EXT=false
if [[ "$EXTENSION" == '.' ]]; then
  EXTENSION=''
  USE_EMPTY_EXT=true
elif [[ -z "$EXTENSION" ]]; then
  USE_ORIG_EXT=true
else
  EXTENSION="${EXTENSION#.}"   # strip leading dot if present
fi

# Default pattern
if [[ -z "$PATTERN" ]]; then
  if [[ -n "$EXTENSION" ]]; then
    PATTERN="*.$EXTENSION"
  else
    PATTERN="*.*"
  fi
fi

# Validate numeric args
if ! [[ "$START" =~ ^[0-9]+$ ]]; then die "Invalid start value: $START"; fi
if ! [[ "$WIDTH" =~ ^[0-9]+$ ]]; then die "Invalid width value: $WIDTH"; fi

# Expand pattern
shopt -s nullglob
# If pattern contains spaces, use eval so it's expanded as intended when quoted by user
if [[ "$PATTERN" == *\ * ]]; then
  eval "files=( $PATTERN )"
else
  files=( $PATTERN )
fi

if [[ ${#files[@]} -eq 0 ]]; then
  die "No files matched pattern: $PATTERN"
fi

# Sorting
sorted=()
case "$SORT" in
  name)
    mapfile -t sorted < <(printf '%s\n' "${files[@]}" | sort)
    ;;
  version)
    mapfile -t sorted < <(printf '%s\n' "${files[@]}" | sort -V)
    ;;
  time)
    # Use modification time (stat -c %Y). If stat fails, exit.
    mapfile -t sorted < <(for f in "${files[@]}"; do
      printf '%s\t%s\n' "$(stat -c %Y -- "$f")" "$f"
    done | sort -n | awk -F'\t' '{print $2}')
    ;;
  *)
    die "Unsupported sort mode: $SORT"
    ;;
esac

# Reverse if requested
if [ "$REVERSE" = true ]; then
  rev=()
  for ((i=${#sorted[@]}-1;i>=0;i--)); do rev+=("${sorted[i]}"); done
  sorted=("${rev[@]}")
fi

count=${#sorted[@]}
info "Preparing to rename $count file(s)."

# Determine padding width if auto
if [[ "$WIDTH" -eq 0 ]]; then
  last=$(( START + count - 1 ))
  WIDTH=${#last}
fi

# Build targets and check for collisions
targets=()
for idx in "${!sorted[@]}"; do
  src="${sorted[$idx]}"
  dir="$(dirname -- "$src")"
  base="$(basename -- "$src")"
  if [[ "$base" == *.* ]]; then orig_ext="${base##*.}"; else orig_ext=""; fi

  num=$(( START + idx ))
  printf -v num_padded "%0${WIDTH}d" "$num"

  if [ "$USE_ORIG_EXT" = true ]; then
    ext="$orig_ext"
  elif [ "$USE_EMPTY_EXT" = true ]; then
    ext=""
  else
    ext="$EXTENSION"
  fi

  # Replace placeholders
  dest_rel="$FORMAT"
  dest_rel="${dest_rel//\{name\}/$NEWNAME}"
  dest_rel="${dest_rel//\{num\}/$num_padded}"
  dest_rel="${dest_rel//\{ext\}/$ext}"
  dest_rel="${dest_rel//\{orig_ext\}/$orig_ext}"

  # If ext is empty and format left a trailing dot, allow user to intentionally remove it
  dest="$dir/$dest_rel"
  targets+=("$dest")
done

# Check for duplicate final target names
declare -A seen
for t in "${targets[@]}"; do
  if [[ -n "${seen[$t]:-}" ]]; then
    die "Target name collision detected: $t (adjust format/start/width)"
  fi
  seen[$t]=1
done

# Check for existing target files and decide behavior
skip_flags=()
declare -A existing_targets
for idx in "${!targets[@]}"; do
  t="${targets[$idx]}"
  if [[ -e "$t" ]]; then
    # remember this existing target path
    existing_targets["$t"]=1
    # also store a normalized version without a leading ./ so comparisons match
    existing_targets["${t#./}"]=1
    if [ "${SKIP_EXISTING:-false}" = true ]; then
      skip_flags[$idx]=true
      info "Will skip renaming ${sorted[$idx]} -> $t (exists)"
    elif [ "${OVERWRITE:-false}" = true ]; then
      skip_flags[$idx]=false
      info "Will overwrite existing target: $t"
    else
      die "Target exists: $t. Use -o to overwrite or -k to skip."
    fi
  else
    skip_flags[$idx]=false
  fi
done

# When skipping existing targets (-k), also skip any source that is the
# same path as one of the existing targets. This prevents moving a file
# that is itself an existing target (e.g. foo_001.jpg) and thus preserves it.
if [ "${SKIP_EXISTING:-false}" = true ]; then
  for sidx in "${!sorted[@]}"; do
    src="${sorted[$sidx]}"
    if [[ -n "${existing_targets[$src]:-}" ]]; then
      skip_flags[$sidx]=true
      info "Will skip source ${src} because it matches an existing target"
    fi
  done
fi

# Two-phase rename: first move sources to unique temporary names, then temp -> final
tmp_prefix=".rename.$$.$(date +%s%N)"
tmpnames=()
staged_indices=()
finalized_indices=()
failure=0

cleanup_on_error() {
  if [[ ${#staged_indices[@]} -gt 0 ]]; then
    err "Attempting rollback of staged files..."
    for idx in "${staged_indices[@]}"; do
      tmp="${tmpnames[$idx]}"
      orig="${sorted[$idx]}"
      if [[ -e "$tmp" ]]; then
        err "Restoring: $tmp -> $orig"
        mv -- "$tmp" "$orig" || err "Failed to restore $tmp -> $orig"
      fi
    done
  fi
}

trap 'rc=$?; if [[ $rc -ne 0 ]]; then cleanup_on_error; fi' EXIT

# Stage (move originals to temporary unique names)
for idx in "${!sorted[@]}"; do
  if [[ "${skip_flags[$idx]:-false}" == true ]]; then
    tmpnames+=("")
    continue
  fi

  src="${sorted[$idx]}"
  dir="$(dirname -- "$src")"
  tmp="$dir/$tmp_prefix.$idx"
  while [[ -e "$tmp" ]]; do tmp="$dir/$tmp_prefix.$idx.$RANDOM"; done
  tmpnames+=("$tmp")

  if [ "$DRY_RUN" = true ]; then
    printf 'DRY RUN: mv -- %q %q\n' "$src" "$tmp"
  else
    info "Staging: $src -> $tmp"
    if ! mv -- "$src" "$tmp"; then
      err "Failed to stage $src -> $tmp"
      failure=1
      break
    fi
    staged_indices+=("$idx")
  fi
done

if [[ $failure -ne 0 ]]; then
  die "Staging failed. Aborting."
fi

# Finalize (move temps to final targets)
for idx in "${!tmpnames[@]}"; do
  tmp="${tmpnames[$idx]}"
  if [[ -z "$tmp" ]]; then
    info "Skipped (target existed): ${sorted[$idx]}"
    continue
  fi
  dest="${targets[$idx]}"

  if [ "$DRY_RUN" = true ]; then
    printf 'DRY RUN: mv -- %q %q\n' "$tmp" "$dest"
  else
    # If dest exists and overwrite is true, remove it first
    if [[ -e "$dest" && "$OVERWRITE" == true ]]; then
      info "Removing existing target (overwrite): $dest"
      if ! rm -f -- "$dest"; then
        err "Failed to remove existing target: $dest"
        failure=1
        break
      fi
    fi

    info "Renaming: $tmp -> $dest"
    if ! mv -- "$tmp" "$dest"; then
      err "Failed to move $tmp -> $dest"
      failure=1
      break
    fi
    finalized_indices+=("$idx")
  fi
done

if [[ $failure -ne 0 ]]; then
  die "Finalization failed. Some files may remain in temporary state. Attempting rollback..."
fi

# If here, success
trap - EXIT
info "Renamed ${#finalized_indices[@]} file(s)."
if [ "$DRY_RUN" = true ]; then
  info "Dry-run mode: no changes were made."
fi
exit 0
