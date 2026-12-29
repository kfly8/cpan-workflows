#!/bin/sh
# Puts Caravan on the PATH of a runner. Its releases have no attestation, so the checksum is here.
set -eu
version=1.0.0
checksum=3d4f7857aeff49a948ae9c5687bb973c5b3e0bb8a38ca3dcea7bb0cfd010947f
name=caravan-x86_64-unknown-linux-musl

cd "$RUNNER_TEMP"
curl -fsSLO "https://github.com/miyagawa/caravan/releases/download/v$version/$name.tar.gz"
echo "$checksum  $name.tar.gz" | sha256sum --check
tar -xzf "$name.tar.gz"
echo "$RUNNER_TEMP/$name" >> "$GITHUB_PATH"
