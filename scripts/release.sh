#!/bin/bash
# Makes and publishes versions.
# Usage: scripts/release.sh major|minor|patch   build, then update VERSION, CHANGELOG.md and the Homebrew
#                                               formula, commit and tag. Nothing is sent to GitHub.
#        scripts/release.sh notes               show the text of the current version's release page
#        scripts/release.sh publish             push the current version and create its release page
set -euo pipefail

fail() {
    echo "$1" >&2
    exit 1
}

cd "$(dirname "$0")/.."
export DEVELOPER_DIR="/Library/Developer/CommandLineTools"

REPOSITORY="https://github.com/prem-raichura/Mac-Widgets"

# The current version's part of the changelog, followed by how to install it.
notes() {
    awk -v heading="## $(cat VERSION) " '/^## /{ ours = (index($0, heading) == 1); next } ours' CHANGELOG.md \
        | perl -0pe 's/\A\s+//; s/\s+\z/\n/'
    cat <<END

### Install

You need macOS 26 or later. The app is built on your own Mac, so there is no file to download here.

With Git:

\`\`\`sh
git clone $REPOSITORY.git && cd Mac-Widgets && ./scripts/build.sh
\`\`\`

With Homebrew:

\`\`\`sh
brew tap prem-raichura/mac-widgets $REPOSITORY
brew install prem-raichura/mac-widgets/mac-widgets && mac-widgets
\`\`\`
END
}

publish() {
    local version
    version="$(cat VERSION)"
    command -v gh >/dev/null || fail "Install GitHub's command line tool first: brew install gh"
    git rev-parse --quiet --verify "refs/tags/v$version" >/dev/null || fail "Version $version has no tag yet."
    [[ -z "$(git status --porcelain)" ]] || fail "Commit your changes first."
    git push origin main "v$version"
    notes | gh release create "v$version" --verify-tag --title "MAC Widgets $version" --notes-file -
}

IFS=. read -r major minor patch < VERSION
case "${1:-}" in
    notes) notes; exit ;;
    publish) publish; exit ;;
    major) new="$((major + 1)).0.0" ;;
    minor) new="$major.$((minor + 1)).0" ;;
    patch) new="$major.$minor.$((patch + 1))" ;;
    *) fail "Usage: scripts/release.sh major|minor|patch|notes|publish" ;;
esac

[[ "$(git branch --show-current)" == "main" ]] || fail "Switch to the main branch first."
[[ -z "$(git status --porcelain)" ]] || fail "Commit your changes first."
if git rev-parse --quiet --verify "refs/tags/v$new" >/dev/null; then fail "Version $new already exists."; fi
awk '/^## /{ unreleased = ($0 == "## Unreleased") } unreleased && /^- /{ found = 1 } END { exit !found }' CHANGELOG.md \
    || fail "List what changed under \"## Unreleased\" in CHANGELOG.md first."

# Put both files back if the tests or the build fail.
trap 'git restore VERSION CHANGELOG.md' EXIT
echo "$new" > VERSION
NEW="$new" TODAY="$(date +%F)" perl -0pi -e 's/^## Unreleased\n/## Unreleased\n\n## $ENV{NEW} ($ENV{TODAY})\n/m' CHANGELOG.md
if [[ -d Tests ]]; then scripts/test.sh; fi
scripts/build.sh --no-install
git commit --quiet --message "Release $new" VERSION CHANGELOG.md
trap - EXIT
git tag --annotate "v$new" --message "MAC Widgets $new"

# The formula names the commit of the release, so it can only follow in a commit of its own.
NEW="$new" COMMIT="$(git rev-parse HEAD)" perl -pi -e \
    's/(tag:\s+)"[^"]*"/$1"v$ENV{NEW}"/; s/(revision:\s+)"[^"]*"/$1"$ENV{COMMIT}"/' Formula/mac-widgets.rb
git commit --quiet --message "Update the Homebrew formula to $new" Formula/mac-widgets.rb

echo
echo "Version $new is ready. To publish it, run:"
echo "    scripts/release.sh publish"
