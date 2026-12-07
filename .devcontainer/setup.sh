#!/usr/bin/env bash
set -euo pipefail

GODOT_VERSION="4.4.1"
TOOLS_DIR="$HOME/.local/bin"
TEMPLATES_DIR="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable"
ANDROID_HOME="$HOME/Android/Sdk"
mkdir -p "$TOOLS_DIR" "$HOME/.local/share/godot" "$ANDROID_HOME"

sudo apt-get update
sudo apt-get install -y --no-install-recommends wget unzip zip curl ca-certificates git

# Godot headless/editor binary
if ! command -v godot >/dev/null 2>&1; then
  wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip" -O /tmp/godot.zip
  unzip -oq /tmp/godot.zip -d /tmp/godot
  install -m 0755 "/tmp/godot/Godot_v${GODOT_VERSION}-stable_linux.x86_64" "$TOOLS_DIR/godot"
fi

# Android command-line tools and SDK packages
if [ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]; then
  mkdir -p "$ANDROID_HOME/cmdline-tools"
  wget -q https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip -O /tmp/android-cmdline.zip
  mkdir -p /tmp/android-cmdline
  unzip -oq /tmp/android-cmdline.zip -d /tmp/android-cmdline
  mv /tmp/android-cmdline/cmdline-tools "$ANDROID_HOME/cmdline-tools/latest"
fi

export ANDROID_HOME
export ANDROID_SDK_ROOT="$ANDROID_HOME"
yes | "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" --licenses >/dev/null
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" \
  "platform-tools" "platforms;android-35" "build-tools;35.0.1" \
  "cmdline-tools;latest" "cmake;3.10.2.4988404" "ndk;28.1.13356709"

# Matching Godot export templates (needed for APK export)
if [ ! -d "$TEMPLATES_DIR" ]; then
  wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" -O /tmp/godot-templates.tpz
  mkdir -p "$TEMPLATES_DIR"
  unzip -oq /tmp/godot-templates.tpz -d /tmp/godot-templates
  if [ -f /tmp/godot-templates/templates.tpz ]; then
    unzip -oq /tmp/godot-templates/templates.tpz -d "$TEMPLATES_DIR"
  else
    cp -a /tmp/godot-templates/. "$TEMPLATES_DIR/"
  fi
fi

cat >> "$HOME/.bashrc" <<'EOF'
export PATH="$HOME/.local/bin:$PATH"
export ANDROID_HOME="$HOME/Android/Sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/temurin-17-jdk-amd64}"
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
EOF

export PATH="$TOOLS_DIR:$PATH"
echo "=== Toolchain versions ==="
godot --version
java -version
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --version
echo "Android SDK: $ANDROID_HOME"
