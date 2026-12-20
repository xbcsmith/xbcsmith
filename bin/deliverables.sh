#!/usr/bin/env bash

PLAN=$(basename ${1})
TITLE=$(head -n1 ${1}| awk -F "# " '{print $NF}')

LANG="Software"
if [ -f "Cargo.toml" ]; then
    LANG="Rust"
elif [ -f "pyproject.toml" ]; then
    LANG="Python"
elif [ -f "go.mod" ]; then
    LANG="Go"
fi

HOOKS="x-${LANG,,}-hooks.sh"

echo -en "You are an elite ${LANG} Developer. Did we miss ANY DELIVERABLES from ANY PHASE or TASK in @${PLAN}  Use Subagents wherever possible. THINK HARD and follow the rules in @AGENTS.md\n\n"

echo -en "${HOOKS} && git add . && git commit -m \"feat: ${TITLE,,} phases complete\" && git push\n\n"
