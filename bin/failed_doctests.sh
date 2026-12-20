#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Brett Smith <xbcsmith@gmail.com>
# SPDX-License-Identifier: Apache-2.0
#
# failed_doctests.sh
#
# Discovers failing doctests one source file at a time (to avoid OOM/timeout
# from running all 900+ doctests in a single pass), collects every failure with
# its file path, line number, and error output, then prints a single consolidated
# agent prompt listing all failures with the last one as the current task.
#
# Usage:
#   ./failed_doctests.sh               # scan all src/ files
#   ./failed_doctests.sh src/foo.rs    # scan a single file
#
# Output:
#   • A progress line per file as it is scanned
#   • A single consolidated agent prompt block listing all failures
#   • The last failure in the list is the one the agent should fix next
#
# Environment variables:
#   VERBOSE=1   Print the full stderr output of each failing test inline
#               (default: only the first 40 lines of stderr are shown)

set -euo pipefail

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

BOLD="\033[1m"
RED="\033[31m"
YELLOW="\033[33m"
GREEN="\033[32m"
CYAN="\033[36m"
RESET="\033[0m"

info()    { echo -e "${CYAN}[info]${RESET}  $*"; }
ok()      { echo -e "${GREEN}[ok]${RESET}    $*"; }
warn()    { echo -e "${YELLOW}[warn]${RESET}  $*"; }
err()     { echo -e "${RED}[error]${RESET} $*"; }
banner()  { echo -e "\n${BOLD}${CYAN}$*${RESET}"; }

VERBOSE="${VERBOSE:-0}"

# ---------------------------------------------------------------------------
# Collect source files to scan
# ---------------------------------------------------------------------------

if [[ $# -gt 0 ]]; then
    # Explicit list passed on the command line
    mapfile -t SOURCE_FILES < <(printf '%s\n' "$@" | sort -u)
else
    # All .rs files under src/ that contain at least one doc-comment line
    # (/// or //!).  Filtering here avoids wasting time on files with no docs.
    mapfile -t SOURCE_FILES < <(
        grep -rl --include="*.rs" -e '^\s*///' -e '^\s*//!' src/ \
            | sort
    )
fi

TOTAL_FILES=${#SOURCE_FILES[@]}
info "Scanning ${TOTAL_FILES} source file(s) for failing doctests…"
echo ""

# ---------------------------------------------------------------------------
# Per-file scanning
# ---------------------------------------------------------------------------

# Arrays that accumulate failures across all files
FAIL_NAMES=()    # full test name, e.g. "src/foo.rs - module::fn (line 42)"
FAIL_FILES=()    # source file path, e.g. "src/foo.rs"
FAIL_LINES=()    # line number as a string
FAIL_ERRORS=()   # stderr blob for the failure (newlines replaced with §)

FILE_IDX=0

for SRC_FILE in "${SOURCE_FILES[@]}"; do
    FILE_IDX=$(( FILE_IDX + 1 ))

    # Build a short filter keyword from the file path that cargo's doctest
    # runner will accept.  We use the file path itself — cargo matches on the
    # test name which starts with "src/path/to/file.rs - …".
    FILTER_KEY="${SRC_FILE}"

    echo -ne "  [${FILE_IDX}/${TOTAL_FILES}] ${SRC_FILE} … "

    # Run doctests for this file only.  We redirect stderr to stdout so we
    # can capture everything; cargo test --doc writes results to stdout and
    # some diagnostics to stderr.
    RAW_OUTPUT="$(cargo test --doc "${FILTER_KEY}" 2>&1)" || true

    # Count passing / failing from the summary line
    PASSED="$(echo "${RAW_OUTPUT}" | grep -E '^test result' | grep -oE '[0-9]+ passed' | grep -oE '[0-9]+' || echo 0)"
    FAILED_COUNT="$(echo "${RAW_OUTPUT}" | grep -E '^test result' | grep -oE '[0-9]+ failed' | grep -oE '[0-9]+' || echo 0)"

    if [[ "${FAILED_COUNT}" == "0" || -z "${FAILED_COUNT}" ]]; then
        echo -e "${GREEN}ok${RESET} (${PASSED:-0} passed)"
        continue
    fi

    echo -e "${RED}${FAILED_COUNT} FAILED${RESET} (${PASSED:-0} passed)"

    # ------------------------------------------------------------------
    # Parse each failing test out of the raw output.
    #
    # Cargo doctest output for a failure looks like:
    #
    #   ---- src/foo.rs - module::Fn (line 42) stdout ----
    #   Test executable failed (exit status: 101).
    #
    #   stderr:
    #
    #   thread 'main' panicked at src/foo.rs:42:5:
    #   called `Result::unwrap()` on an `Err` value: …
    #   …
    #
    # We also pick up the single-line "… FAILED" entries to get test names.
    # ------------------------------------------------------------------

    # Collect failing test names from the "… FAILED" lines
    mapfile -t FILE_FAIL_NAMES < <(
        echo "${RAW_OUTPUT}" \
            | grep " \.\.\. FAILED$" \
            | sed 's/ \.\.\. FAILED$//'  \
            | sed 's/^test //'
    )

    for TEST_NAME in "${FILE_FAIL_NAMES[@]}"; do
        # Extract line number from "… (line N)" suffix
        LINE_NUM="$(echo "${TEST_NAME}" | grep -oE '\(line [0-9]+\)' | grep -oE '[0-9]+' || echo '?')"

        # Extract the error block for this specific test.
        # The block starts at "---- <test_name> stdout ----" and ends just
        # before the next "---- " block or the "failures:" summary line.
        # We use awk for reliable multi-line extraction.
        ERROR_BLOCK="$(
            echo "${RAW_OUTPUT}" | awk \
                -v target="---- ${TEST_NAME} stdout ----" \
                '
                found && /^---- / { exit }
                found && /^failures:$/ { exit }
                found { print }
                $0 == target { found=1 }
                '
        )"

        # Trim leading/trailing blank lines from the error block
        ERROR_BLOCK="$(echo "${ERROR_BLOCK}" | sed '/^[[:space:]]*$/d')"

        if [[ -z "${ERROR_BLOCK}" ]]; then
            ERROR_BLOCK="(no stderr captured — test binary may have timed out)"
        fi

        FAIL_NAMES+=("${TEST_NAME}")
        FAIL_FILES+=("${SRC_FILE}")
        FAIL_LINES+=("${LINE_NUM}")
        # Store newlines encoded as § so we can keep a flat array
        FAIL_ERRORS+=("${ERROR_BLOCK//$'\n'/§}")
    done
done

echo ""

# ---------------------------------------------------------------------------
# Consolidated agent prompt
# ---------------------------------------------------------------------------

TOTAL_FAILURES=${#FAIL_NAMES[@]}

if [[ "${TOTAL_FAILURES}" -eq 0 ]]; then
    ok "No failing doctests found across ${TOTAL_FILES} file(s)."
    exit 0
fi

# The target failure is always the last one in the list — the agent works
# through the list from bottom to top, removing items as they are fixed,
# so re-running the script always points at the next one to fix.
LAST=$(( TOTAL_FAILURES - 1 ))
TARGET_NAME="${FAIL_NAMES[$LAST]}"
TARGET_FILE="${FAIL_FILES[$LAST]}"
TARGET_LINE="${FAIL_LINES[$LAST]}"
TARGET_ERROR_BLOB="${FAIL_ERRORS[$LAST]}"
TARGET_ERROR="${TARGET_ERROR_BLOB//§/$'\n'}"

# Show limited error output unless VERBOSE=1
if [[ "${VERBOSE}" == "1" ]]; then
    DISPLAY_ERROR="${TARGET_ERROR}"
else
    DISPLAY_ERROR="$(echo "${TARGET_ERROR}" | head -40)"
    LINE_COUNT="$(echo "${TARGET_ERROR}" | wc -l | tr -d ' ')"
    if [[ "${LINE_COUNT}" -gt 40 ]]; then
        DISPLAY_ERROR="${DISPLAY_ERROR}
… (${LINE_COUNT} lines total — re-run with VERBOSE=1 to see all)"
    fi
fi

# Derive a targeted re-run command using the leaf function name so the agent
# can verify just this one test without running all 900+.
FUNC_NAME="$(echo "${TARGET_NAME}" | sed 's| (line [0-9]*)$||' | awk -F' - ' '{print $NF}' | awk -F'::' '{print $NF}')"
if [[ -n "${FUNC_NAME}" && "${FUNC_NAME}" != "${TARGET_FILE}" ]]; then
    TARGETED_CMD="cargo test --doc \"${FUNC_NAME}\""
else
    TARGETED_CMD="cargo test --doc \"${TARGET_FILE}\""
fi

# ---------------------------------------------------------------------------
# Print the single consolidated prompt
# ---------------------------------------------------------------------------

echo -e "${BOLD}${YELLOW}─── Agent Prompt ───────────────────────────────────────────${RESET}"
echo ""
echo "The following doctests are failing in the antares project."
echo ""

# Numbered list of all failures
for (( i=0; i<TOTAL_FAILURES; i++ )); do
    printf "  %3d. %s\n" "$(( i+1 ))" "${FAIL_NAMES[$i]}"
done

echo ""
cat <<PROMPT
**Your task** (fix ONE doctest only — the LAST one in the list above):

1. Read the doctest at \`${TARGET_FILE}\` line ${TARGET_LINE}.
2. Identify the root cause from the error below.
3. Fix the doctest so it compiles and passes. Common causes:
   - The example calls \`.unwrap()\` on a \`Result\` that returns \`Err\` —
     use \`?\` or restructure the setup so the precondition is met.
   - The example uses outdated function signatures or field names — update
     to match the current implementation.
   - The example requires data (e.g. a loaded campaign) that must be set up
     inline — provide the minimum necessary setup.
   - If the example cannot be made runnable, mark it \`\`\`rust,no_run\`\`\`
     and add a comment explaining why.
4. After editing, verify ONLY this test passes with:
   \`\`\`
   ${TARGETED_CMD}
   \`\`\`
   Confirm the output contains "0 failed" before proceeding.
5. Do NOT fix any other doctests in this pass — one at a time only.
6. Do NOT run \`cargo test --doc\` without a filter — it will time out.

**Error for \`${TARGET_NAME}\`**:
\`\`\`
${DISPLAY_ERROR}
\`\`\`
PROMPT

echo -e "${BOLD}${YELLOW}────────────────────────────────────────────────────────────${RESET}"
echo ""
info "Fix each failure above one at a time, starting from the last."
info "After fixing all of them, run the full doc-test suite in small batches:"
echo ""
echo "    # Run per source file to stay within memory/time limits:"
find src/ -name "*.rs" -exec grep -l '^\s*///' {} \; 2>/dev/null \
    | sort \
    | sed "s|.*|    cargo test --doc '&'|" \
    | head -5
echo "    … (one line per file)"
echo ""
info "Or run the nextest suite to confirm no regressions:"
echo "    cargo nextest run --all-features"
echo ""
