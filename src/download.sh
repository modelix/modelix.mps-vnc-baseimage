#!/bin/bash

# Downloads a file and verifies it against the checksum its publisher provides.
#
# Usage: download <url> <checksum url> <sha256|sha512> <file>

set -euo pipefail

url="$1"
checksum_url="$2"
algorithm="$3"
file="$4"

echo "Downloading $url"
curl --fail --silent --show-error --location --retry 5 --connect-timeout 30 -o "$file" "$url"
# The checksum files contain the checksum, optionally followed by the file name
expected="$(curl --fail --silent --show-error --location --retry 5 --connect-timeout 30 "$checksum_url" | cut -d' ' -f1)"
echo "$expected  $file" | "${algorithm}sum" --check --quiet
