#!/usr/bin/env bash

PHASE_NUMBER=$1
IMPLEMENTATION_PLAN=$2
PLAN=$(basename ${IMPLEMENTATION_PLAN})
PHASE_TEXT=$(grep "# Phase ${PHASE_NUMBER}: " ${IMPLEMENTATION_PLAN} | awk -F "#" '{print $NF}')
COMMIT_TEXT=$(echo ${PHASE_TEXT,,} | awk -F":" '{ sub(/^[[:space:]]+/, "", $NF); print $NF }')
COMMIT_TEXT=$(echo ${COMMIT_TEXT} | sed -e "s/\`//g")

LANG="Software"
if [ -f "Cargo.toml" ]; then
    LANG="Rust"
elif [ -f "pyproject.toml" ]; then
    LANG="Python"
elif [ -f "go.mod" ]; then
    LANG="Go"
fi

HOOKS="x-${LANG,,}-hooks.sh"

echo -en "You are an elite ${LANG} Developer. Implement ${PHASE_TEXT} from @${PLAN} Use subagents for parallel work. DO NOT SKIP TASKS or DELIVERABLES. THINK HARD and follow the rules in @AGENTS.md\n\n"


echo -en "x-rust-hooks.sh && git add . && git commit -m \"feat: ${COMMIT_TEXT,,} phase ${PHASE_NUMBER} complete\" && git push\n\n"
