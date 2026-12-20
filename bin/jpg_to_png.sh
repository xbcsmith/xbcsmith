#!/usr/bin/env sh
# SPDX-FileCopyrightText: 2026 Brett Smith <xbcsmith@gmail.com>
# SPDX-License-Identifier: Apache-2.0
#
# jpg_to_png.sh — Convert JPG/JPEG files to PNG using ImageMagick.
#
# Usage:
#   jpg_to_png.sh [OPTIONS] FILE [FILE ...]
#   jpg_to_png.sh [OPTIONS] -d DIRECTORY
#
# Options:
#   -d DIR    Convert all .jpg/.jpeg files in DIR (non-recursive)
#   -o DIR    Write output PNGs to DIR (default: same directory as each input)
#   -r        Recurse into subdirectories when used with -d
#   -h        Show this help message

set -eu

# ── helpers ───────────────────────────────────────────────────────────────────

usage() {
    cat <<'EOF'
Usage:
  jpg_to_png.sh [OPTIONS] FILE [FILE ...]
  jpg_to_png.sh [OPTIONS] -d DIRECTORY

Options:
  -d DIR    Convert all .jpg/.jpeg files in DIR (non-recursive by default)
  -o DIR    Write output PNGs to DIR (default: same directory as each input)
  -r        Recurse into subdirectories when used with -d
  -h        Show this help message

Examples:
  jpg_to_png.sh photo.jpg
  jpg_to_png.sh -o out/ photo.jpg scan.jpeg
  jpg_to_png.sh -d assets/images
  jpg_to_png.sh -d assets/images -o out/ -r
EOF
    exit 0
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

require_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "'$1' not found — install ImageMagick first"
}

# ── convert one file ──────────────────────────────────────────────────────────

convert_file() {
    src="$1"
    out_dir="$2"

    # Derive output path: replace extension with .png
    base="$(basename "$src")"
    base_noext="${base%.*}"

    if [ -n "$out_dir" ]; then
        dst="${out_dir}/${base_noext}.png"
    else
        src_dir="$(dirname "$src")"
        dst="${src_dir}/${base_noext}.png"
    fi

    if magick "$src" "$dst"; then
        printf 'converted: %s -> %s\n' "$src" "$dst"
    else
        printf 'failed:    %s\n' "$src" >&2
        return 1
    fi
}

# ── argument parsing ──────────────────────────────────────────────────────────

input_dir=""
output_dir=""
recurse=0
files=""

while getopts "d:o:rh" opt; do
    case "$opt" in
        d) input_dir="$OPTARG" ;;
        o) output_dir="$OPTARG" ;;
        r) recurse=1 ;;
        h) usage ;;
        *) die "unknown option — run with -h for help" ;;
    esac
done
shift $((OPTIND - 1))

# ── pre-flight ────────────────────────────────────────────────────────────────

require_cmd magick

if [ -n "$output_dir" ]; then
    mkdir -p "$output_dir" || die "cannot create output directory: $output_dir"
fi

# ── collect and convert ───────────────────────────────────────────────────────

errors=0

if [ -n "$input_dir" ]; then
    [ -d "$input_dir" ] || die "not a directory: $input_dir"

    if [ "$recurse" -eq 1 ]; then
        find "$input_dir" -type f \( -iname "*.jpg" -o -iname "*.jpeg" \) | \
        while IFS= read -r f; do
            convert_file "$f" "$output_dir" || errors=$((errors + 1))
        done
    else
        find "$input_dir" -maxdepth 1 -type f \( -iname "*.jpg" -o -iname "*.jpeg" \) | \
        while IFS= read -r f; do
            convert_file "$f" "$output_dir" || errors=$((errors + 1))
        done
    fi
elif [ $# -gt 0 ]; then
    for f in "$@"; do
        [ -f "$f" ] || { printf 'skipping: %s (not a file)\n' "$f" >&2; continue; }
        convert_file "$f" "$output_dir" || errors=$((errors + 1))
    done
else
    die "no input specified — run with -h for help"
fi

[ "$errors" -eq 0 ] || die "$errors file(s) failed to convert"
