#!/usr/bin/env bash
#
cat << EOF 
Analyze all documentation in the docs/ directory and create a comprehensive cleanup plan following these steps:

## Step 1: Inventory Current Documentation

List all documentation files organized by directory. For each file, identify:
- File name and location
- Apparent purpose
- Target audience (developer, user, contributor)
- Classification (tutorial, how-to, explanation, reference, or unclear)
- Status (current, outdated, historical cruft, misclassified)

## Step 2: Identify Problems

Document these categories of issues:

### Historical Cruft
- Implementation summaries generated during development
- Phase completion reports
- Temporary planning documents
- AI agent output not intended for end users
- Development logs and progress tracking

### Misclassified Documents

Use Diataxis Framework to identify:
- Tutorials in wrong location (should be learning-oriented, step-by-step)
- How-To guides misplaced (should be task-oriented, problem-solving)
- Explanations miscategorized (should be understanding-oriented, conceptual)
- Reference material misfiled (should be information-oriented, specifications)

### Quality Issues

- Outdated content referencing removed features
- Redundant documents covering same topics
- Incomplete or stub documents
- Broken internal links
- Inconsistent formatting or naming

## Step 3: Analyze Current Codebase

Before making recommendations:
1. Examine package manifest (package.json, Cargo.toml, setup.py, etc.)
2. Review README.md to understand actual project purpose
3. Search codebase for public APIs, commands, or interfaces
4. Identify core features that need documentation
5. Verify which documented features still exist
6. Check for AGENTS.md or similar development guidelines

## Step 4: Create Cleanup Plan

Organize cleanup into phases:

### Phase 1: Delete Historical Content

List files to delete with rationale:
- Why they're not user-facing
- What value (if any) they provided during development
- Where information is preserved (git history, actual implementation)

### Phase 2: Reclassify Documents

For each misclassified document:
- Current location and classification
- Correct Diataxis category
- New location path
- Any content splitting needed

Apply Diataxis Framework rigorously:

**Tutorials** (docs/tutorials/):
- Learning-oriented: Teaching concepts
- Takes user by the hand through series of steps
- Gets learner started
- Example: "Getting Started with [Project]"

**How-To Guides** (docs/how-to/):
- Task-oriented: Solving specific problems
- Assumes some knowledge
- Shows how to accomplish goal
- Example: "How to Configure Authentication"

**Explanation** (docs/explanation/):
- Understanding-oriented: Clarifying concepts
- Discusses why, not how
- Provides context and background
- Example: "Understanding the Component System"

**Reference** (docs/reference/):
- Information-oriented: Technical specifications
- Dry, factual description
- Accurate and complete
- Example: "API Reference" or "Configuration Options"

Note: If project has AGENTS.md, follow its Diataxis categorization rules.

### Phase 3: Identify Documentation Gaps

List missing essential documentation:
- Core features without how-to guides
- Getting started tutorial if missing
- Command/API reference if incomplete
- Architecture explanation if complex system

### Phase 4: Create Documentation Index

Design new docs/README.md with:
- Quick links to common tasks
- Documentation organized by Diataxis type
- Documentation organized by feature area
- Clear navigation structure

## Step 5: Provide Implementation Checklist

Create actionable checklist with:
- [ ] Specific files to delete
- [ ] Specific files to move with source → destination
- [ ] Specific files to create with purpose
- [ ] Links to verify
- [ ] Validation steps

Include time estimates for each phase.

## Step 6: Define Success Criteria

Specify measurable outcomes:
- Target file count reduction
- Zero misclassified documents
- Complete coverage of core features
- All links functional
- Clear navigation path for common tasks

## Diataxis Decision Tree

Use this decision tree when classifying documentation:

Is it a step-by-step tutorial?
├─ YES → docs/tutorials/
└─ NO
   ├─ Is it solving a specific task?
   │  ├─ YES → docs/how-to/
   │  └─ NO
   │     ├─ Is it explaining concepts/architecture?
   │     │  ├─ YES → docs/explanation/
   │     │  └─ NO
   │     │     └─ Is it reference material?
   │     │        └─ YES → docs/reference/

Note: If project has AGENTS.md with documented Diataxis rules, use that decision
tree instead as it contains project-specific guidance.

## Deliverables

- [] Comprehensive cleanup plan
- [] Current state analysis
- [] Problems identified
- [] Phase-by-phase cleanup strategy
- [] Implementation checklist
- [] Success criteria
- [] Timeline estimates

## Quality Standards

Ensure the plan follows these standards:
- File names use lowercase_with_underscores.md (except README.md)
- No emojis in documentation
- All code blocks specify language
- Internal links use relative paths
- Follows project's documentation conventions

For projects with AGENTS.md or similar development guidelines:
- Read AGENTS.md first to understand project-specific rules
- Follow file naming conventions (e.g., lowercase_with_underscores.md)
- Apply code quality requirements (e.g., cargo fmt, clippy for Rust)
- Use project-specific commit message formats
- Follow project's Diataxis implementation if documented
- Run validation commands specified in guidelines

**MANDATORY**: All Markdown files must pass linting and formatting checks:

markdownlint --fix --config .markdownlint.json "\${FILE}"
prettier --write --parser markdown --prose-wrap always "\${FILE}"

Write a plan with a phased approach to clean up the documentation. Use Subagents wherever possible. THINK HARD and follow the rules in @PLAN.md

[Document Cleanup Implementation Plan.md](./docs/explanation/document_cleanup_implementation_plan.md)

EOF