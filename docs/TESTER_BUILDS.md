# Automatic tester builds

Every push to `main` builds a release APK on GitHub and sends it to the
playtesters through **Firebase App Distribution**. Each tester gets an email
with a download link and the list of changes (the commit messages).

- Workflow: `.github/workflows/tester-build.yml`
- Pushes that only change `docs/` or `.md` files do not send a build.
- To send a build by hand: GitHub → **Actions** → **Tester build** → **Run workflow**.
- Every run also keeps the APK for 14 days on its run page (Artifacts).

It needs a one-time setup: one signing key, Firebase access, and six GitHub
secrets. Until the secrets exist, the workflow fails with a message saying
which one is missing. Nothing is sent.

## 1. Make the signing key (once, ever)

Every build must be signed with the same key, or testers' phones refuse the
update. Make it once and keep a backup somewhere safe, **outside the repo**.
If it is lost, every tester has to uninstall and reinstall the game.

In PowerShell, in a folder outside the repo:

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore tester-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias apeiron
```

It asks for a password and a few name questions (any answers are fine).
Use the same password for the key when asked, or press Enter to reuse it.

Copy the key as text, ready to paste into a secret:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\tester-release.jks")) | Set-Clipboard
```

## 2. Firebase access

1. Firebase console → project → **App Distribution** → **Get started**
   (for the Android app `ba.apeiron.dungeons_of_apeiron`).
2. Google Cloud console for the same project → **IAM & Admin** →
   **Service accounts** → **Create service account** (e.g. `github-tester-builds`).
   Give it the role **Firebase App Distribution Admin**.
3. Open it → **Keys** → **Add key** → **Create new key** → **JSON**.
   A `.json` file downloads. Its whole contents go into the secret below,
   then delete the file. Never commit it.

## 3. GitHub secrets

GitHub repo → **Settings** → **Secrets and variables** → **Actions** →
**New repository secret**. Needs admin rights on the repo.

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | The text copied in step 1 |
| `ANDROID_KEYSTORE_PASSWORD` | The keystore password from step 1 |
| `ANDROID_KEY_ALIAS` | `apeiron` |
| `ANDROID_KEY_PASSWORD` | The key password (same as the keystore one if you pressed Enter) |
| `FIREBASE_SERVICE_ACCOUNT` | Whole contents of the JSON file from step 2 |
| `TESTER_EMAILS` | Tester emails separated by commas, e.g. `a@gmail.com,b@gmail.com` |

The tester emails live only in this secret, not in the repo. To add or remove
a tester, edit the secret (removing someone from the secret does not remove
them from Firebase; do that under App Distribution → Testers & Groups).

## 4. What testers do

1. Open the first email from Firebase App Distribution and accept the invite.
2. Tap the download link on their Android phone and allow installing from
   this source when Android asks.
3. **Once only:** if they have an older copy that was installed another way
   (e.g. a debug APK sent by hand), uninstall it first. It was signed with a
   different key, so the new one cannot install over it.

After that, every new build arrives as a new email.

## Local builds

`android/key.properties` (never committed) turns on the release key locally:

```
storeFile=app/tester-release.jks
storePassword=...
keyAlias=apeiron
keyPassword=...
```

Without that file, `flutter build apk --release` signs with the debug key,
as before.
