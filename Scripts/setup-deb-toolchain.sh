#!/usr/bin/env bash
set -euo pipefail

: "${THEOS:?Set THEOS to a fresh directory}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
sudo apt-get update
sudo apt-get install -y --no-install-recommends build-essential fakeroot rsync libxml2 libtinfo6
git init -q "$THEOS"
git -C "$THEOS" fetch --depth 1 https://github.com/roothide/theos.git 958fea4f779943505b15b93c88bb4db8d97b346d
git -C "$THEOS" checkout -q --detach FETCH_HEAD
git -C "$THEOS" submodule update --init --recursive
mkdir -p "$THEOS/toolchain" "$THEOS/sdks"

fetch_archive() {
    local url="$1" digest="$2" destination="$3"
    curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' -o archive.tar.xz "$url"
    echo "$digest  archive.tar.xz" | sha256sum --check
    tar -xf archive.tar.xz -C "$destination"
}
fetch_archive https://github.com/L1ghtmann/llvm-project/releases/download/test-210562a/iOSToolchain-x86_64.tar.xz \
    a72a7a577e2fbe2838b6b5e9c72034fa7d114af96f0e1d4b016f18730ce4056e "$THEOS/toolchain"
fetch_archive https://github.com/theos/sdks/releases/download/master-146e41f/iPhoneOS16.5.sdk.tar.xz \
    5e0fd3f01266cce4ce012d4a99b38eb56578fca40d09edc81cd83dee958202fb "$THEOS/sdks"
