#!/usr/bin/env bash

# Replace `src` with the JavaScript sources of a tagged libphonenumber
# release and commit them on a new `support/update-libphonenumber-x-y-z`
# branch. Nothing in `src` is touched until the release has been
# downloaded and unpacked successfully.

set -euo pipefail

if [ $# -ne 1 ] || [ -z "$1" ]; then
  echo "A release version must be supplied (e.g. 7.0.1)." >&2

  exit 1
fi

version=$1

if ! [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Invalid release version \"$version\" (expected e.g. 7.0.1)." >&2

  exit 1
fi

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
branch=support/update-libphonenumber-${version//./-}

cd "$root"

if git show-ref --verify --quiet "refs/heads/$branch"; then
  echo "Branch $branch already exists." >&2

  exit 1
fi

if [ -n "$(git status --porcelain -- src)" ]; then
  echo "src has uncommitted changes." >&2

  exit 1
fi

workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT

# Download the requested tagged release.
echo "Downloading release $version..."

curl -fsSL "https://github.com/google/libphonenumber/archive/refs/tags/v$version.tar.gz" -o "$workdir/release.tar.gz"

tar -xzf "$workdir/release.tar.gz" -C "$workdir"

upstream=$workdir/libphonenumber-$version/javascript/i18n/phonenumbers

if [ ! -d "$upstream" ]; then
  echo "Release $version has no javascript/i18n/phonenumbers directory." >&2

  exit 1
fi

# Replace everything in src except our own entry point.
find src -mindepth 1 -maxdepth 1 ! -name index.js -exec rm -rf {} +

cp "$upstream"/* src/

if [ -z "$(git status --porcelain -- src)" ]; then
  echo "src already matches release $version, nothing to update." >&2

  exit 1
fi

# Prepare a new branch for this update.
git checkout -b "$branch"

git add -A src

# Commit with the standard message.
git commit -m "Update libphonenumber@$version"

echo "Done!"
