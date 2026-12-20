#!/usr/bin/env bash
#

cat << EOF
# Unfinished Implementation Discovery Prompt

Analyze this codebase for unfinished implementations and missing deliverables.

## Phase 1: Static Signal Scan

Search the entire codebase for incomplete work markers. Record every match with
its file path and line number.

**Code-level markers:**

- TODO, FIXME, HACK, XXX, BUG in comments
- NotImplementedError, not implemented, unimplemented!(), todo!(),
  raise NotImplementedError, panic!("not implemented") in source
- Stub bodies: functions whose entire body is pass, return nil,
  return null, return {}, return [], or a single placeholder string
- Skipped tests: t.Skip, xit(, xdescribe(, skip(, @pytest.mark.skip,
  pending(
- PLACEHOLDER, STUB, DUMMY, FAKE in identifiers or string literals

**Structural signals:**

- Interface or abstract methods with no concrete implementation
- Feature flags that are permanently false or disabled
- Configuration keys referenced in code but absent from config files or docs

## Phase 2: Plan and Documentation Reconciliation

Locate planning documents (PLAN.md, ROADMAP.md, SPEC.md, files under
docs/) and compare each phase, task, and deliverable against the codebase.
Classify each as fully implemented, partially implemented, or not started. Flag
anything described as complete that is missing or stubbed in code.

## Phase 3: Analysis and Action Plan

For each finding, assess its impact across correctness (runtime panics, nil
dereferences, missing validation), security (bypassed auth, hardcoded
credentials), and architecture (broken contracts, interface gaps, design
inconsistencies).

Write a plan with a phased approach to complete features. Use Subagents wherever possible. THINK HARD and follow the rules in @PLAN.md

[Feature Completion Plan](./feature_completion_plan.md)

EOF
