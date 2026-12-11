#!/bin/bash

# Installs MPS into /mps with a Java runtime that matches the architecture of the image.
#
# JetBrains publishes a Linux aarch64 distribution only since MPS 2026.2. For older versions the platform independent
# distribution is used, which contains the native libraries for all platforms, but no JBR. The aarch64 build of the JBR
# that the x64 distribution bundles is installed into it.

set -euo pipefail

MPS_VERSION="$1"
MPS_HOME=/mps
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

MPS_MAJOR_VERSION="$(grep -oE '^20[0-9]{2}\.[0-9]+' <<< "$MPS_VERSION")"
MPS_BASE_URL="https://download.jetbrains.com/mps/${MPS_MAJOR_VERSION}"
JBR_BASE_URL="https://cache-redirector.jetbrains.com/intellij-jbr"

case "$(uname -m)" in
  x86_64) ARCH=x64 ;;
  aarch64 | arm64) ARCH=aarch64 ;;
  *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

# Downloads $1 into $WORK_DIR and verifies it against the checksum file JetBrains publishes next to it.
download() {
  local url="$1" checksum_suffix="$2" algorithm="$3"
  local file
  file="$WORK_DIR/$(basename "$url")"
  echo "Downloading $url"
  curl --fail --silent --show-error --location --retry 5 -o "$file" "$url"
  local expected
  expected="$(curl --fail --silent --show-error --location --retry 5 "${url}${checksum_suffix}" | cut -d' ' -f1)"
  echo "$expected  $file" | "${algorithm}sum" --check --quiet
}

exists() {
  curl --fail --silent --head --location -o /dev/null "$1"
}

install_tar() {
  download "$1" .sha256 sha256
  mkdir -p "$MPS_HOME"
  tar -xzf "$WORK_DIR/$(basename "$1")" -C "$MPS_HOME" --strip-components=1
  rm "$WORK_DIR/$(basename "$1")"
}

install_zip_with_jbr() {
  local zip_url="${MPS_BASE_URL}/MPS-${MPS_VERSION}.zip"
  download "$zip_url" .sha256 sha256
  # -o: some versions contain duplicate entries
  unzip -q -o "$WORK_DIR/$(basename "$zip_url")" -d "$WORK_DIR/unzipped"
  rm "$WORK_DIR/$(basename "$zip_url")"
  mv "$WORK_DIR"/unzipped/* "$MPS_HOME"
  rm -rf "$MPS_HOME/bin/win" "$MPS_HOME/bin/mac"
  find "$MPS_HOME" -type f \( -name '*.dll' -o -name '*.dylib' -o -name '*.jnilib' -o -name '*.exe' \) -delete

  # mps.sh sets jna.boot.library.path to lib/jna, where the platform specific distributions have the native library of
  # JNA. The platform independent one has a sub folder per architecture.
  mv "$MPS_HOME/lib/jna/$ARCH/libjnidispatch.so" "$MPS_HOME/lib/jna/"
  find "$MPS_HOME/lib/jna" -mindepth 1 -type d -exec rm -rf {} +

  # Format: <version>b<build>, e.g. 21.0.11b1163.125
  local runtime_build
  runtime_build="$(grep '^mps.runtimeBuild=' "$MPS_HOME/build.properties" | cut -d'=' -f2)"
  if [ -z "$runtime_build" ]; then
    echo "mps.runtimeBuild is missing in $MPS_HOME/build.properties" >&2
    exit 1
  fi
  local jbr_version="${runtime_build%b*}" jbr_build="${runtime_build##*b}" jbr_url=""
  for flavor in jbr_jcef jbr; do
    jbr_url="${JBR_BASE_URL}/${flavor}-${jbr_version}-linux-${ARCH}-b${jbr_build}.tar.gz"
    if exists "$jbr_url"; then break; fi
  done
  download "$jbr_url" .checksum sha512
  mkdir -p "$MPS_HOME/jbr"
  tar -xzf "$WORK_DIR/$(basename "$jbr_url")" -C "$MPS_HOME/jbr" --strip-components=1
  rm "$WORK_DIR/$(basename "$jbr_url")"
}

if [ "$ARCH" = x64 ]; then
  install_tar "${MPS_BASE_URL}/MPS-${MPS_VERSION}.tar.gz"
elif exists "${MPS_BASE_URL}/MPS-${MPS_VERSION}-aarch64.tar.gz"; then
  install_tar "${MPS_BASE_URL}/MPS-${MPS_VERSION}-aarch64.tar.gz"
else
  install_zip_with_jbr
fi

"$MPS_HOME/jbr/bin/java" -version
