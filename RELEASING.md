# Releasing Expense Tracker (Android)

How the app is identified, signed, built and shared. Read this before
building an APK for anyone else.

## App ID: `com.x3ksis.expensetracker`

The app ID (Android's `applicationId`) is the app's permanent name on every
phone and on Google Play. It is set in `android/app/build.gradle.kts`, and
the Kotlin code lives in the same package
(`android/app/src/main/kotlin/com/x3ksis/expensetracker/`).

- **It never changes.** An update only installs over an app with the same
  ID *and* the same signing key. A different ID is a different app.
- **No domain is needed.** The reversed-domain style is only a convention;
  nothing checks that you own `x3ksis.com`. Google Play only checks that no
  other app uses the ID, and Android developer verification (worldwide from
  2027) registers it under your verified identity.
- **It was `com.example.flutter_expensetracker` until 4 Dec 2026.** Phones
  with that older build see the new one as a different app: uninstall the
  old one first. Nothing is lost, because signing in syncs everything back.
- `DetectedPaymentRepositoryNotifications.ownPackage` holds the ID too, so
  the app skips its own notifications. Keep them in step.

## The release key

Release builds are signed with a permanent upload key kept outside the
project. **Losing it means friends can't install updates over their copy,
and they have to uninstall and reinstall.** (On Google Play with Play App
Signing, a lost upload key can be reset through Play support.)

### Create it (once)

Run this yourself in a terminal and type the passwords when asked. Never
paste passwords into a chat, a commit or a file in the project.

```powershell
mkdir $env:USERPROFILE\keys
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v `
  -keystore $env:USERPROFILE\keys\expensetracker-upload.jks `
  -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

It asks for a keystore password, then your name and place (these go into
the certificate; your name and `ZM` are enough), then a key password (press
Enter to use the same one).

### Point the build at it

Copy `android/key.properties.example` to `android/key.properties` and fill
in the two passwords and the path to the `.jks` file. Both
`key.properties` and `*.jks` are in `android/.gitignore`: never commit
them.

Without `key.properties`, release builds fall back to this computer's
debug key and Gradle prints a warning. Don't share those builds.

### Back it up

Keep copies of `expensetracker-upload.jks` and its passwords somewhere other
than this computer, e.g. a password manager plus a USB stick or private
cloud storage. Check the backup opens before relying on it.

### Check which key signed an APK

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -printcert -jarfile build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

The owner should be your name, not `CN=Android Debug`.

## Building

1. Raise the version in `pubspec.yaml` (`version: 1.0.1+2`: the number after
   `+` must go up with every build you share, or phones refuse the update).
2. Build from VS Code's terminal or a normal terminal (Claude's shell can't
   download Gradle dependencies):

   ```powershell
   flutter build apk --release --split-per-abi
   ```

3. Share `build\app\outputs\flutter-apk\app-arm64-v8a-release.apk` (almost
   every phone). `app-armeabi-v7a-release.apk` is for old 32-bit phones;
   `flutter build apk --release` gives one larger APK that installs
   anywhere.

For Google Play, build an app bundle instead: `flutter build appbundle`.

## Why phones warn about the APK, and what helps

Sideloaded finance apps get extra scrutiny:

- **Notification access.** Reading notifications (how the app captures
  MoMo and bank payments) is one of the permissions banking malware abuses,
  so Play Protect warns about sideloaded apps that ask for it, and in some
  countries blocks them. On Google Play it is allowed with a clear
  explanation (the Phone permissions page gives one).
- **Debug key and `com.example` ID.** Fixed: permanent key and real ID.
- **Battery permission.** Removed: Allow now opens the phone's battery list
  instead of asking for `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.
- **Samsung Auto Blocker (Knox).** Blocks every app not from the Play
  Store or Galaxy Store, whatever it is. To install: Settings → Security and
  privacy → Auto Blocker → off, install, then turn it back on.

### Asking Play Protect to review it

If Play Protect still warns, submit the release APK through the
[Play Protect appeals form](https://support.google.com/googleplay/android-developer/contact/protectappeals).
It asks for the APK's SHA-256 hash:

```powershell
(Get-FileHash build\app\outputs\flutter-apk\app-arm64-v8a-release.apk -Algorithm SHA256).Hash
```

Google doesn't reply, and every new build has a new hash.

### The lasting fix: Google Play internal testing

Apps installed from Google Play aren't blocked by Play Protect or Auto
Blocker. A Play developer account costs a one-time US$25. Internal testing
reaches up to 100 testers by link, with no public listing. It also covers
Android developer verification, which from 2027 blocks sideloaded apps from
unverified developers on most phones.
