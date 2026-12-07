# Development setup

## GitHub Codespaces

The repository devcontainer installs:
- Godot 4.4.1
- OpenJDK 17
- Android SDK command-line tools
- Android platform 35, build-tools 35.0.1, platform-tools
- Android NDK r28b and CMake
- Matching Godot export templates

After changing the devcontainer configuration, run **Codespaces: Rebuild Container** once.

## Verify the toolchain

```bash
godot --version
java -version
sdkmanager --list_installed
```

## Android export

In Godot Editor, configure Editor Settings > Export > Android:
- Java SDK Path: the OpenJDK 17 installation path (`echo "$JAVA_HOME"`)
- Android SDK Path: `$ANDROID_HOME`

A debug APK can be exported after an Android export preset is created in Project > Export. Do not commit release keystores or passwords. Keep release signing credentials in GitHub Actions secrets only.
