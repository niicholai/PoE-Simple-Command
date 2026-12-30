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

## Verify

From `app/`:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build windows
```

The built app is at `build/windows/x64/runner/Release/psc.exe`.
