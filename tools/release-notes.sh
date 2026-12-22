#!/usr/bin/env bash
# Prints the release notes: how to install, and the changelog's section for the current version.
# Fails if the changelog has none.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/.*kVersion = "CF188_Core \([0-9.]*\)".*/\1/p' src/lua/cf188_core.cpp)
notes=$(awk -v head="## [$version]" 'index($0, "## ") == 1 { on = index($0, head) == 1; next } on' CHANGELOG.md)
[ -n "$version" ] && [ -n "${notes//[[:space:]]/}" ] || { echo "CHANGELOG.md has no section for version '$version'" >&2; exit 1; }
cat <<EOF
**Install:** close DCS, download \`FA-18C-Land-Navigation-$version.zip\` below, unzip it and double-click \`Install.cmd\`.
**How to use it:** the pilot guide is \`docs/GUIDE.md\`, in the zip and in the repository.
$notes
EOF
