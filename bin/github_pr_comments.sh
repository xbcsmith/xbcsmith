#!/usr/bin/env bash
set -euo pipefail

# github_pr_comments.sh
# Fetch GitHub PR review comments (or issue comments) and print selected fields.
# Outputs each comment as a JSON object filtered with jq:
# { user: .user.login, file: .path, line: .line, body: .body }

print_usage() {
  cat <<'USAGE'
Usage: github_pr_comments.sh [-r owner/repo] [-n NUMBER] [-i|--review-comments] [-h]

Options:
  -r, --repo OWNER/REPO   GitHub repo (defaults to git remote 'origin' if in a git repo)
  -n, --number NUMBER     Pull request (or issue) number (defaults to gh pr view / gh issue view)
  -i, --issues            Fetch only PR conversation comments
      --review-comments   Fetch only inline review comments
      --review-summaries  Fetch only submitted review summaries
  -h, --help              Show this help

Examples:
  github_pr_comments.sh                 # run in a checked-out repo on a branch with an open PR
  github_pr_comments.sh -r org/repo -n 79
  github_pr_comments.sh -r org/repo -n 123 -i   # get PR conversation comments
  github_pr_comments.sh -r org/repo -n 123 --review-comments
USAGE
}

# Defaults
repo=""
number=""
comment_mode="all"

# Parse args
while [[ $# -gt 0 ]]; do
  case "$1" in
    -r|--repo)
      if [[ -z "${2-}" ]]; then echo "Missing argument for $1" >&2; print_usage; exit 2; fi
      repo="$2"; shift 2;;
    -n|--number|--pr)
      if [[ -z "${2-}" ]]; then echo "Missing argument for $1" >&2; print_usage; exit 2; fi
      number="$2"; shift 2;;
    -i|--issues)
      comment_mode="issues"; shift;;
    --review-comments)
      comment_mode="reviews"; shift;;
    --review-summaries)
      comment_mode="summaries"; shift;;
    -h|--help)
      print_usage; exit 0;;
    --)
      shift; break;;
    -* )
      echo "Unknown option: $1" >&2; print_usage; exit 2;;
    * )
      # allow a lone numeric argument as the number
      if [[ -z "$number" && "$1" =~ ^[0-9]+$ ]]; then
        number="$1"; shift
      else
        echo "Unknown argument: $1" >&2; print_usage; exit 2
      fi
      ;;
  esac
done

# Ensure required tools are available
for cmd in gh jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 3
  fi
done

# Resolve repo if not provided
if [[ -z "$repo" ]]; then
  if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    remote_url=$(git remote get-url origin 2>/dev/null || true)
    if [[ -z "$remote_url" ]]; then
      remote_url=$(git remote -v | awk '/github.com/ {print $2; exit}')
    fi
    if [[ -z "$remote_url" ]]; then
      echo "Could not determine repo from git remote. Provide with -r owner/repo" >&2
      exit 4
    fi
    repo=$(echo "$remote_url" | sed -E 's#.*github.com[:/]+##; s#\.git$##')
  else
    echo "Not in a git repo and no --repo provided. Provide repo with -r owner/repo" >&2
    exit 4
  fi
fi

# Sanitize repo (in case a URL was passed)
repo=$(echo "$repo" | sed -E 's#.*github.com[:/]+##; s#\.git$##')
if [[ "$repo" != */* ]]; then
  echo "Invalid repo format; must be owner/repo. Got: $repo" >&2
  exit 5
fi

# Resolve PR/issue number if not provided
if [[ -z "$number" ]]; then
  if [[ "$comment_mode" == "issues" ]]; then
    number=$(gh issue view --repo "$repo" --json number --jq '.number' 2>/dev/null || true)
  else
    number=$(gh pr view --repo "$repo" --json number --jq '.number' 2>/dev/null || true)
  fi
  if [[ -z "$number" ]]; then
    echo "PR/issue number not provided and could not be auto-detected. Provide with -n NUMBER" >&2
    exit 6
  fi
fi

# Build API path
print_issue_comments() {
  gh api "repos/${repo}/issues/${number}/comments" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    --paginate |
    jq '.[] | {user: .user.login, file: null, line: null, body: .body}'
}

print_review_comments() {
  gh api "repos/${repo}/pulls/${number}/comments" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    --paginate |
    jq '.[] | {user: .user.login, file: .path, line: (.line // .original_line), body: .body}'
}

print_review_summaries() {
  gh api "repos/${repo}/pulls/${number}/reviews" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    --paginate |
    jq '.[] | select(.body != null and .body != "") | {user: .user.login, file: null, line: null, body: .body}'
}

echo -e "Fetching comments for ${repo} #${number}...\n"
echo -e "PR Comment verify it is an actual bug. If it is an actual bug create a plan of action. Wait for my approval to apply the fix.\n"

case "$comment_mode" in
  issues)
    print_issue_comments
    ;;
  reviews)
    print_review_comments
    ;;
  summaries)
    print_review_summaries
    ;;
  all)
    print_issue_comments
    print_review_comments
    print_review_summaries
    ;;
esac
