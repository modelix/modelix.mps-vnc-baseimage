#!/bin/bash

# MPS shows the "End User Agreement" and "Data Sharing" dialogs at startup if the vendor is JetBrains.
# See
# - https://github.com/JetBrains/intellij-community/blob/777669cc01eb14e6fcf2ed3ba11d2c1d3832d6e2/platform/platform-impl/src/com/intellij/idea/eua.kt#L19-L20
# - https://github.com/JetBrains/MPS/blob/418307944be761dd1e62af65881c8eade086386f/plugins/mps-build/solutions/mpsBuild/source_gen/jetbrains/mps/ide/build/mps.sh#L224
# - https://github.com/JetBrains/MPS/blob/418307944be761dd1e62af65881c8eade086386f/plugins/mps-build/solutions/mpsBuild/source_gen/jetbrains/mps/ide/build/mps.sh#L57

set -euo pipefail

MPS_HOME=/mps
BRANDING_JAR="$MPS_HOME/lib/branding.jar"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

sed -i "s/^IDEA_VENDOR_NAME='JetBrains'$/IDEA_VENDOR_NAME='Modelix'/" "$MPS_HOME/bin/mps.sh"
grep -q "^IDEA_VENDOR_NAME='Modelix'$" "$MPS_HOME/bin/mps.sh"

# IdeaApplicationInfo.xml until MPS 2025.1, MPSApplicationInfo.xml since 2025.2
APP_INFO="$(unzip -Z1 "$BRANDING_JAR" | grep -E '^idea/[A-Za-z]*ApplicationInfo\.xml$')"
unzip -q "$BRANDING_JAR" "$APP_INFO" -d "$WORK_DIR"
sed -i "s/JetBrains s\.r\.o\./Modelix/" "$WORK_DIR/$APP_INFO"
grep -q 'name="Modelix"' "$WORK_DIR/$APP_INFO"
(cd "$WORK_DIR" && zip -q "$BRANDING_JAR" "$APP_INFO")
