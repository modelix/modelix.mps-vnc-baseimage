#!/bin/bash

# Checks an image built from src/Dockerfile: its content, and that MPS starts, opens the default project and is
# reachable through the web UI.
#
# Usage: test/smoke-test.sh <image> [<screenshot output file>]

set -euo pipefail

IMAGE="$1"
SCREENSHOT_FILE="${2:-}"
STARTUP_TIMEOUT_SECONDS="${STARTUP_TIMEOUT_SECONDS:-600}"
TEST_DIR="$(cd "$(dirname "$0")" && pwd)"
CONTAINER="mps-vnc-smoke-test-$$"

FAILURES=0
pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1"; FAILURES=$((FAILURES + 1)); }
check() {
  local description="$1"; shift
  local output
  if output="$("$@" 2>&1)"; then
    pass "$description"
  else
    fail "$description"
    echo "$output" | sed 's/^/    /'
  fi
}
in_image() {
  docker run --rm --entrypoint /bin/bash "$IMAGE" -c "$1"
}
in_container() {
  docker exec "$CONTAINER" /bin/bash -c "$1"
}

echo "### Content of $IMAGE"

check "MPS runs on a JBR for the architecture of the image" in_image '
  set -e
  case "$(uname -m)" in x86_64) expected=x86_64 ;; aarch64) expected=aarch64 ;; esac
  grep -q "^OS_ARCH=\"$expected\"" /mps/jbr/release
  /mps/jbr/bin/java -version'

check "java on the PATH is JBR 25" in_image 'java -version 2>&1 | grep -q "JBR-25"'

for tool in mvn ant git curl wget zip unzip; do
  check "$tool is installed" in_image "command -v $tool"
done
check "mvn runs" in_image 'mvn --version'
check "ant runs" in_image 'ant -version'

check "native libraries of both JBRs find their dependencies" in_image '
  missing="$(for lib in /mps/jbr/lib/libawt_xawt.so /mps/jbr/lib/libfontmanager.so /mps/jbr/lib/libjsound.so \
                        /opt/jbr/lib/libawt_xawt.so /opt/jbr/lib/libfontmanager.so /opt/jbr/lib/libjsound.so; do
               ldd "$lib" | grep "not found" | grep -v "libjvm.so" | sed "s|^|$lib: |"
             done)"
  echo "$missing"
  [ -z "$missing" ]'

check "the vendor of MPS is patched" in_image "grep -q \"^IDEA_VENDOR_NAME='Modelix'\" /mps/bin/mps.sh"

check "the branding of MPS is patched" in_image '
  set -e
  app_info="$(unzip -Z1 /mps/lib/branding.jar | grep -E "^idea/[A-Za-z]*ApplicationInfo\.xml$")"
  unzip -p /mps/lib/branding.jar "$app_info" | grep -q "<company[^>]*name=\"Modelix\""'

check "/mps-config is the config directory MPS uses" in_image '
  set -e
  selector="$(sed -n "s/^IDEA_PATHS_SELECTOR=//p" /mps/bin/mps.sh)"
  [ "$(readlink -f /mps-config)" = "/config/home/.config/Modelix/$selector" ]
  [ -f /mps-config/options/trusted-paths.xml ]'

check "the indexes of the default project were built" in_image '
  set -e
  selector="$(sed -n "s/^IDEA_PATHS_SELECTOR=//p" /mps/bin/mps.sh)"
  [ -n "$(find "/config/home/.cache/Modelix/$selector/index" -type f -print -quit)" ]'

check "install-plugins.sh installs a zipped plugin" in_image '
  set -e
  mkdir -p /tmp/plugin/smoke-test-plugin/lib
  touch /tmp/plugin/smoke-test-plugin/lib/smoke-test-plugin.jar
  (cd /tmp/plugin && zip -qr /mps-plugins/smoke-test-plugin.zip smoke-test-plugin)
  /install-plugins.sh >/dev/null
  [ -f /mps/plugins/smoke-test-plugin/lib/smoke-test-plugin.jar ]
  [ -z "$(ls -A /mps-plugins)" ]'

echo "### Startup of $IMAGE"

cleanup() {
  if [ "$FAILURES" -gt 0 ]; then
    echo "### Container log"
    docker logs "$CONTAINER" 2>&1 | tail -n 100 || true
  fi
  docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker run -d --name "$CONTAINER" -p 127.0.0.1::5800 "$IMAGE" >/dev/null
WEB_PORT="$(docker port "$CONTAINER" 5800/tcp | head -n 1 | sed 's/.*://')"

# The log of the current start of MPS. idea.log also contains the log of the index warmup during the build.
current_idea_log() {
  docker exec "$CONTAINER" sh -c 'log="$(find /config/home/.cache -name idea.log -path "*/log/*" | head -n 1)"; [ -n "$log" ] && cat "$log"' 2>/dev/null \
    | awk '/IDE STARTED/ { n = 0 } { lines[n++] = $0 } END { for (i = 0; i < n; i++) print lines[i] }'
}
project_opened() {
  local log
  log="$(current_idea_log)"
  ! grep -q "args: warmup" <<< "$log" && grep -q "Project 'default-mps-project' is opened" <<< "$log"
}
# Lines that match a pattern of a check, but are expected:
# - The integration into the global menu of desktop environments isn't needed and its library (libdbm) exists only for
#   x64 in MPS versions without an aarch64 distribution.
IGNORED_LOG_LINES='GlobalMenuLinux|/bin/linux/libdbm\.so'
no_entries_matching() {
  local matches
  matches="$(current_idea_log | grep -E "$1" | grep -vE "$IGNORED_LOG_LINES")"
  echo "$matches" | head -n 20
  [ -z "$matches" ]
}

deadline=$((SECONDS + STARTUP_TIMEOUT_SECONDS))
web_ui=false
opened=false
while [ $SECONDS -lt $deadline ]; do
  if [ "$web_ui" = false ] && curl -fsS -o /dev/null "http://127.0.0.1:$WEB_PORT/"; then
    web_ui=true
  fi
  if [ "$opened" = false ] && project_opened; then
    opened=true
  fi
  if [ "$web_ui" = true ] && [ "$opened" = true ]; then break; fi
  if [ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER")" != true ]; then break; fi
  sleep 5
done

if [ "$web_ui" = true ]; then pass "the web UI responds"; else fail "the web UI responds"; fi
if [ "$opened" = true ]; then pass "MPS opened the default project"; else fail "MPS opened the default project"; fi

# Startup activities that run after the project is opened can still log errors
sleep 20

check "Xvnc runs without blacklist and without TCP port" in_container \
  'ps -eo args | grep "[X]vnc " | grep -- "-UseBlacklist=0" | grep -q -- "-rfbport=-1"'

# The command can be prefixed with an emulator, e.g. Rosetta when testing amd64 images on macOS
check "MPS runs on its bundled JBR with the patched vendor" in_container \
  'ps -eo args | grep -E "^(\S*(rosetta|qemu)\S* )?/mps/jbr/bin/java " | grep -q -- "-Didea.vendor.name=Modelix"'

check "idea.log contains no errors about missing native libraries" \
  no_entries_matching 'UnsatisfiedLinkError|cannot open shared object file'

check "idea.log contains no SEVERE entries" no_entries_matching ' SEVERE - '

if [ -n "$SCREENSHOT_FILE" ]; then
  docker cp "$TEST_DIR/Screenshot.java" "$CONTAINER:/tmp/Screenshot.java"
  if in_container 'DISPLAY=:0 java /tmp/Screenshot.java /tmp/screenshot.png' \
     && docker cp "$CONTAINER:/tmp/screenshot.png" "$SCREENSHOT_FILE"; then
    echo "Screenshot saved to $SCREENSHOT_FILE"
  else
    echo "Taking a screenshot failed"
  fi
fi

if [ "$FAILURES" -gt 0 ]; then
  echo "### $FAILURES check(s) failed"
  exit 1
fi
echo "### All checks passed"
