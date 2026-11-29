# GearLog (free Firebase Spark edition)

Runs on the **free Spark plan: no credit card, no billing account.**
Flutter + Firestore + Firebase Auth + Firebase Hosting + Gemini (free tier through Firebase AI Logic).

## What changed compared with the paid (Blaze) design

Cloud Functions, Cloud Storage and Vertex AI all need a billing account, so their jobs moved:

| Feature | Paid design | This free edition |
|---|---|---|
| Planner and reminders | Scheduled Cloud Function + FCM push | Runs **on the phone** when you open the app or save data; reminders are **local notifications** |
| Record checks (odometer, duplicates, outliers) | Cloud Function trigger | Same rules, run on the phone right after saving |
| Receipt AI | Function calling Vertex Gemini | App calls **Gemini Developer API** directly via Firebase AI Logic (free tier) |
| Assistant retrieval | Embeddings + vector search | **Keyword search** over manual chunks you load once (script on your PC) |
| Receipt images | Cloud Storage | Compressed JPEG (under ~750 KB) stored **inside Firestore**; saved only after you confirm |
| Passport | Cloud Function page + access log | Snapshot in Firestore + static page on **Firebase Hosting**; no view counter |
| Account delete / export | Functions | Done by the app on the device |
| PDF receipts | Supported | Not supported (photos only) |
| App Check, Crashlytics | Included | Left out to keep setup simple (optional later) |

Everything else (vehicles, timeline, scanner confirm screen, planner maths, analytics, documents, technician approval, PDF export, light/dark mode, offline mode) is unchanged.

## Step-by-step Firebase setup (first time)

Button names in the console change now and then. If something looks different, look for the closest match, and **never click "Upgrade"** or add a card.

### 1. Install the tools
* Flutter SDK + Android Studio (Android SDK, an emulator or a phone).
* Node.js 20 or 22 from nodejs.org.
* In a terminal:
```bash
npm install -g firebase-tools
dart pub global activate flutterfire_cli
```
If `flutterfire` is "not found", add Dart's pub-cache `bin` folder to your PATH (Flutter's install docs show where).

### 2. Create the project
1. console.firebase.google.com → **Create a project** → name `gearlog-dev` → turn Google Analytics **off** → Create.
2. Leave the plan as **Spark**. You will never need Blaze for this edition.

### 3. Authentication
**Build → Authentication → Get started → Sign-in method** → enable **Email/Password**, then enable **Google** (choose your email as the support email).

### 4. Firestore database
**Build → Firestore Database → Create database** → pick a location near you (e.g. `asia-south1`; it cannot be changed later) → **Production mode** → Enable.

### 5. Gemini AI (free)
**Build → AI Logic** (also shown as "Firebase AI Logic") → **Get started** → choose **Gemini Developer API** (not Vertex AI) → enable. This is the free path; it creates the API key for you.

### 6. Hosting (for the passport page) and a Web app
1. Click the **`</>` Web** icon on the project overview → register an app named `gearlog-web` (no need to tick Hosting) → continue until done. This makes the web config the passport page needs.
2. **Build → Hosting → Get started** and click through (you will deploy from the terminal in step 9).

### 7. Connect the Flutter app
In the unzipped `gearlog_free` folder:
```bash
flutter create --org com.group23 --project-name gearlog .
del test\widget_test.dart            # macOS/Linux: rm test/widget_test.dart
firebase login
flutterfire configure                # pick gearlog-dev, platform: android
flutter pub get
```
Edit two Android files:
* `android/app/src/main/AndroidManifest.xml`, inside `<manifest>`:
  ```xml
  <uses-permission android:name="android.permission.CAMERA"/>
  <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
  ```
* `android/app/build.gradle(.kts)`: set `minSdk` to **23** (or higher).

### 8. Google sign-in key (SHA-1)
```bash
cd android
gradlew signingReport        # macOS/Linux: ./gradlew signingReport
```
Copy the **SHA-1** and **SHA-256** from the `debug` variant → Firebase **Project settings → Your apps → Android app → Add fingerprint** → paste both → run `flutterfire configure` again. Every teammate repeats this with their own machine, and you add them under **Project settings → Users and permissions**.

### 9. Deploy the security rules and the passport page
```bash
firebase use --add                   # choose gearlog-dev
firebase deploy --only firestore,hosting
```
Without this step the app shows "permission denied". Your passport links will look like `https://<project-id>.web.app/p/<token>`.

### 10. Check the model name
Open `lib/core/ai_service.dart`. The constant `geminiModelName` must be a currently available Gemini Flash model; check ai.google.dev/gemini-api/docs/models and edit it if the default has been retired.

### 11. Run
```bash
flutter run
```
Try in order: create account → add vehicle (check Firestore: `users/<you>/vehicles` and a `schedules` subcollection with 14 items) → add a record → scan a receipt → Assistant → Passport (open the link in a browser).

### 12. Give the assistant a manual (optional, still free)
1. Firebase **Project settings → Service accounts → Generate new private key**. Save the JSON **outside Git** (it is already in `.gitignore`). Treat it like a password.
2. Put a public owner's-manual PDF in `scripts/`, then:
```bash
cd scripts
npm install
set GOOGLE_APPLICATION_CREDENTIALS=C:\path\to\serviceAccountKey.json     # macOS/Linux: export ...
node ingestManual.mjs axio.pdf Toyota Axio 2012 2018 "Toyota Axio Owner's Manual"
```
Make and model must match the vehicle profile (letters, any case). Check Firestore for `kb_chunks`.

## Tests
```bash
flutter test
```
Covers the planner worked example (Report 9.3), analytics, record checks, receipt validation, status chip.

## Free-tier limits and honest caveats

* **Firestore free quota** (roughly 50k reads and 20k writes per day, 1 GiB) is ample for a class project. Receipt photos use the most space. Check current numbers on the Firebase pricing page.
* **Gemini free tier has rate limits and quotas that Google changes.** If you see "quota" errors, wait and retry. **On the free tier, Google may use submitted content to improve its products, so use test or non-sensitive receipts** and say this in your report's privacy section.
* **Client-side protections can be bypassed** by a malicious user (the daily question counter, the planner, the flags). That is fine for a demo and should be stated as a limitation. The paid design (previous zip) moves them to servers.
* The passport is a **snapshot**: create a new one to share newer records. Revoking takes effect on the next page load.
* If the Firebase Console asks you to upgrade, features like Functions and Storage stay locked; this edition does not use them.

## Verified vs not verified
* **Executed here:** syntax and behaviour of the passport web page (token hashing and the Firestore response decoder) and the ingest script's syntax. The same planner and record-check rules were run earlier as 10 passing tests in the paid-design project.
* **Written but not compiled or run** (no Flutter SDK, Firebase project or network in my environment): all Dart code and the Security Rules. Expect a first round of compile fixes from package version drift: run `flutter pub upgrade`, `flutter analyze`, and fix what it reports. Check the `firebase_ai` API names against its current docs.
