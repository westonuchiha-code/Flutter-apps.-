#!/usr/bin/env bash
# Uploads $FILE to the $TAG pre-release (creator_fast.yml), replacing the
# asset of the same name, the way ci.yml's per-job "Publish this build now"
# does - unless the release already holds a build of a NEWER commit (one that
# contains this one), so a late, older run never replaces a newer build.
# Needs GH_TOKEN, GH_REPO, TAG, APP, FILE, GITHUB_SHA, GITHUB_REF_NAME.
set -uo pipefail

# The sha the release was last built from: "commit <full sha>" (this
# workflow's notes) or "Built from <ref> @ <sha7>." (ci.yml's notes).
published_sha() {
  local body sha
  body=$(gh release view "$TAG" --json body --jq .body 2>/dev/null) || return 0
  sha=$(printf '%s' "$body" | grep -oE 'commit [0-9a-f]{40}' | head -1 | cut -d' ' -f2)
  [ -n "$sha" ] || sha=$(printf '%s' "$body" | grep -oE '@ [0-9a-f]{7,40}' | head -1 | cut -d' ' -f2)
  printf '%s' "$sha"
}

# True when the published commit is strictly ahead of ours (contains it).
newer_is_published() {
  local pub status
  pub=$(published_sha)
  [ -n "$pub" ] || return 1
  case "$GITHUB_SHA" in "$pub"*) return 1 ;; esac  # same commit
  status=$(gh api "repos/$GH_REPO/compare/$GITHUB_SHA...$pub" --jq .status 2>/dev/null) || return 1
  echo "Release holds ${pub::7}; compared with ${GITHUB_SHA::7} it is: $status"
  [ "$status" = ahead ]
}

if newer_is_published; then
  echo "::notice::$TAG already has a newer build; not replacing it with ${GITHUB_SHA::7}."
  exit 0
fi

ok=false
for i in 1 2 3 4 5; do
  # A missing release (first build, or ci.yml's publish job is between its
  # delete and create) is created, as ci.yml's per-job upload does.
  gh release view "$TAG" >/dev/null 2>&1 ||
    gh release create "$TAG" --prerelease --target "$GITHUB_SHA" \
      --title "$APP (latest build)" --notes "Being built…" || true
  if gh release upload "$TAG" "$FILE" --clobber; then ok=true; break; fi
  sleep $((i * 10))
done
$ok || { echo "::error::Could not upload $FILE to $TAG"; exit 1; }

gh release edit "$TAG" --notes "Built from ${GITHUB_REF_NAME} @ ${GITHUB_SHA::7} (fast lane; commit ${GITHUB_SHA}).
Android: download the .apk on your phone and open it to install.
Windows (if included): unzip and run $APP.exe." || true
