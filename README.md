# GearLog

A Flutter vehicle lifecycle and maintenance management application based on the project proposal and project report.

## Implemented

- Email/Google sign-in flow
- Multi-vehicle profile management
- Service timeline and record entry
- Receipt-scan confirmation flow
- Explainable dual-metric maintenance planner
- Grounded assistant chat interface
- Spending and TCO analytics
- Document vault
- Digital Service Passport controls
- Settings and account actions
- Local demo state
- Firebase rules and emulator configuration

## Run

```powershell
flutter pub get
flutter run
```

## Test

```powershell
flutter test
flutter analyze
flutter build apk --debug
```

The Android debug APK is at `build/app/outputs/flutter-apk/app-debug.apk`.

## Firebase

Create a Firebase project, connect Android with `flutterfire configure`, enable Authentication and Firestore, and deploy the rules and the Cloud Functions described in the project report.
