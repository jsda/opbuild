#!/usr/bin/env bash
# Prune old GitHub releases while retaining the newest KEEP releases.
# The current release tag is always protected.
set -Eeuo pipefail

: "${REPO:?REPO must be set}"
KEEP="${KEEP:-5}"
CURRENT_TAG="${CURRENT_TAG:-}"
DRY_RUN="${DRY_RUN:-0}"

if ! [[ "$KEEP" =~ ^[1-9][0-9]*$ ]]; then
  echo "KEEP must be a positive integer" >&2
  exit 2
fi

if [[ "${RELEASES_JSON_STDIN:-0}" == "1" ]]; then
  releases_json="$(cat)"
else
  command -v gh >/dev/null 2>&1 || {
    echo "GitHub CLI (gh) is required" >&2
    exit 127
  }
  releases_json="$(gh release list --repo "$REPO" --limit 1000 --json tagName,publishedAt)"
fi

if ! jq -e 'type == "array"' >/dev/null <<<"$releases_json"; then
  echo "Release data must be a JSON array" >&2
  exit 1
fi

mapfile -t tags_to_prune < <(
  jq -r --arg current "$CURRENT_TAG" --argjson keep "$KEEP" '
    sort_by(.publishedAt // "") | reverse
    | to_entries[]
    | select(.key >= $keep)
    | .value.tagName
    | select(type == "string" and length > 0 and . != $current)
  ' <<<"$releases_json"
)

for tag in "${tags_to_prune[@]}"; do
  echo "  - $tag"
  if [[ "$DRY_RUN" != "1" ]]; then
    gh release delete "$tag" --repo "$REPO" --yes
  fi
done
