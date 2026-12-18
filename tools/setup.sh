#!/usr/bin/env bash
# Richtet die lokalen Werkzeuge für „Immunity the last cell 2“ unter Linux ein.
#   bash tools/setup.sh            # Godot + Export-Templates
#   bash tools/setup.sh --android  # zusätzlich Android-SDK (benötigt JDK 17)
# Voraussetzungen: curl, unzip, git; für MCP Node.js 22+.
set -euo pipefail
VER=4.8
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOLS="$ROOT/tools"
DL="$TOOLS/downloads"
mkdir -p "$DL"

get() { [ -f "$2" ] || { echo "Lade $1"; curl -fSL --retry 3 -o "$2" "$1"; }; }

# Godot-Editor
if [ ! -x "$TOOLS/godot/Godot_v${VER}-stable_linux.x86_64" ]; then
  get "https://github.com/godotengine/godot/releases/download/${VER}-stable/Godot_v${VER}-stable_linux.x86_64.zip" "$DL/godot.zip"
  mkdir -p "$TOOLS/godot"
  unzip -o -q "$DL/godot.zip" -d "$TOOLS/godot"
  chmod +x "$TOOLS/godot/Godot_v${VER}-stable_linux.x86_64"
fi

# Export-Templates
TPL="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${VER}.stable"
if [ ! -f "$TPL/version.txt" ]; then
  get "https://github.com/godotengine/godot/releases/download/${VER}-stable/Godot_v${VER}-stable_export_templates.tpz" "$DL/templates.tpz"
  rm -rf "$DL/tpl" && mkdir -p "$DL/tpl" "$TPL"
  unzip -o -q "$DL/templates.tpz" -d "$DL/tpl"
  mv -f "$DL/tpl/templates/"* "$TPL/"
fi
echo "Godot $VER und Export-Templates sind bereit."

# Klassen-Cache und Importe einmal erzeugen
GODOT_MCP_RUNTIME=0 "$TOOLS/godot/Godot_v${VER}-stable_linux.x86_64" --headless --path "$ROOT" --import >/dev/null 2>&1 || true
echo "Projekt importiert. Editor: tools/godot/Godot_v${VER}-stable_linux.x86_64 --path . -e"
echo "ffmpeg (nur für tools/gen_audio.py) bitte über die Paketverwaltung installieren."

if [ "${1:-}" = "--android" ]; then
  SDK="$TOOLS/android-sdk"
  SM="$SDK/cmdline-tools/latest/bin/sdkmanager"
  if [ ! -x "$SM" ]; then
    get "https://dl.google.com/android/repository/commandlinetools-linux-13114758_latest.zip" "$DL/cmdline.zip"
    rm -rf "$DL/cl" && mkdir -p "$DL/cl" "$SDK/cmdline-tools"
    unzip -o -q "$DL/cmdline.zip" -d "$DL/cl"
    mv "$DL/cl/cmdline-tools" "$SDK/cmdline-tools/latest"
  fi
  echo "Bitte die Android-SDK-Lizenzen lesen und bestätigen:"
  "$SM" --sdk_root="$SDK" --licenses
  "$SM" --sdk_root="$SDK" "platform-tools" "build-tools;36.1.0" "platforms;android-36"
  echo
  echo "Im Godot-Editor unter Editor > Editoreinstellungen > Export > Android eintragen:"
  echo "  Android SDK Path: $SDK"
  echo "  Java SDK Path:    (Pfad zu deinem JDK 17, z. B. /usr/lib/jvm/java-17-openjdk-amd64)"
fi
