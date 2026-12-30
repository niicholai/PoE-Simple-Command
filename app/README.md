# PoE Simple Command

Flutter Windows shell for PoE Simple Command (PSC), package `psc`.

## Toolchain

- Flutter 3.50.4 (stable channel), Dart 3.14.4
- Windows desktop target with Visual Studio C++ build tools

## Run

From `app/`:

```powershell
flutter pub get
flutter run -d windows
```

The main screen opens a user-supplied PoB2 XML file, shows the imported source and selected skill, and previews one support replacement. The calculator needs the pinned local PoB2 runtime, LuaJIT executable, and wrapper script before previewing.

Set the runtime configuration with environment variables before launching:

```powershell
$env:PSC_POB2_RUNTIME = "<PoB2 0.28.1 runtime directory>"
$env:PSC_POB2_LUAJIT = "<path to luajit.exe>"
$env:PSC_POB2_WRAPPER = "<path to scripts/pob2/evaluate.lua>" # optional if the app runs inside the repo tree
flutter run -d windows
```

The same values can be supplied at build or run time with `--dart-define=PSC_POB2_RUNTIME=...`, `--dart-define=PSC_POB2_LUAJIT=...`, and optional `--dart-define=PSC_POB2_WRAPPER=...`. Without a complete configuration, the screen still imports a file and shows a calculation configuration error when previewing.

## Verify

From `app/`:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build windows
```

Real PoB2 tests are opt-in with `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, and `PSC_POB2_BUILD_XML` (plus optional `PSC_POB2_LEGACY_BUILD_XML`).

The built app is at `build/windows/x64/runner/Release/psc.exe`.
