#!/bin/sh
# Puts Caravan on the PATH of a runner, for a release: the version and the checksum are locked here.
set -eu
version=1.0.1
checksum=65696887529a778b8fbb39afc0acc432989a4ebabdffa7865149c75c06d80e9e
name=caravan-x86_64-unknown-linux-musl

cd "$RUNNER_TEMP"
curl -fsSLO "https://github.com/miyagawa/caravan/releases/download/v$version/$name.tar.gz"
echo "$checksum  $name.tar.gz" | sha256sum --check
tar -xzf "$name.tar.gz"
echo "$RUNNER_TEMP/$name" >> "$GITHUB_PATH"
