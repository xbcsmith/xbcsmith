#!/usr/bin/env bash

IMPLEMENTATION_PLAN=$1
PLAN=$(basename ${IMPLEMENTATION_PLAN})

cat << EOF
# Plan Review Prompt

Review the following plan @${PLAN} for accuracy, completeness, and scope. Make
sure it covers all the necessary work to fully implement the features. This
should cover core system, domain, application, and any documentation
updates/creation. Deliverables should be well defined and the Phases and Tasks
should be laid out in order of implementation with clear language that an AI
Agent can understand.

## AI-Optimized Implementation Standards

- Use explicit, unambiguous language with zero interpretation required
- Structure all content as machine-parsable formats (tables, lists, structured
  data)
- Include specific file paths, line numbers, and exact code references where
  applicable
- Define all variables, constants, and configuration values explicitly
- Provide complete context within each task description
- Include validation criteria that can be automatically verified

THINK HARD and follow the rules in @PLAN.md

EOF
