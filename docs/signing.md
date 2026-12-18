# Folio release signing

Folio's release key is created **once** and reused for every release.
Never rotate it, never commit it, never paste passwords or private keys
into chat.

## 1. Create the keystore (local machine)

```bash
bash scripts/setup-signing.sh            # ~/folio-release.jks, alias "folio"
```

This runs `keytool` with RSA 3072 and 10000-day validity (PKCS12).
Keep an encrypted offline backup of the `.jks` file plus its passwords
in a password manager. If this key is lost, Folio can never be updated
in place again.

## 2. GitHub environment secrets

Repo → Settings → Environments → New environment: `android-release`.
Add these secrets (values read from your machine only):

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 ~/folio-release.jks` (encoding only, not encryption) |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_ALIAS` | `folio` |
| `ANDROID_KEY_PASSWORD` | key password (same as store password for PKCS12) |

Optional `gh` route (reads values from stdin, nothing in shell history):

```bash
base64 -w0 ~/folio-release.jks | gh secret set ANDROID_KEYSTORE_BASE64 --env android-release
gh secret set ANDROID_KEYSTORE_PASSWORD --env android-release
gh secret set ANDROID_KEY_ALIAS --env android-release --body folio
gh secret set ANDROID_KEY_PASSWORD --env android-release
```

## 3. How CI uses it

`.github/workflows/release.yml` (tag `v*` or manual dispatch) fails
immediately, naming any missing secret. It reconstructs the keystore
in `$RUNNER_TEMP` with restrictive permissions, writes
`android/key.properties` (git-ignored), builds
`flutter build apk --release`, and deletes the signing material even
on failure. There is **no debug-signing fallback** for release: the
Gradle build itself fails at `packageRelease` without
`key.properties`.

Debug builds use applicationId suffix `.dev`
(`com.abybijo.folio.dev`) so they install beside the release app.
