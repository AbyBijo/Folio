#!/usr/bin/env bash
# One-time Folio release keystore creation. Run LOCALLY (Linux/macOS/Termux
# with a JDK installed). The keystore and passwords must NEVER be committed
# or pasted into chat. See docs/signing.md for the full guide.
set -euo pipefail

OUT="${1:-$HOME/folio-release.jks}"
ALIAS="${2:-folio}"

if [ -e "$OUT" ]; then
  echo "Refusing to overwrite existing keystore: $OUT" >&2
  echo "Folio's signing key must stay the same for every release." >&2
  exit 1
fi

command -v keytool >/dev/null || { echo "keytool not found - install a JDK 17 first." >&2; exit 1; }

echo "Creating RSA 3072 keystore at: $OUT (alias: $ALIAS)"
echo "You will be prompted for passwords. Store them in a password manager"
echo "and keep an encrypted offline backup of this file."
keytool -genkeypair -v \
  -keystore "$OUT" \
  -alias "$ALIAS" \
  -keyalg RSA -keysize 3072 \
  -validity 10000 \
  -storetype PKCS12

chmod 600 "$OUT"
echo
echo "Done. Next: docs/signing.md - add the four android-release secrets."
echo "Base64 for ANDROID_KEYSTORE_BASE64 (encoding only, NOT encryption):"
echo "  base64 -w0 \"$OUT\"   # Linux"
echo "  base64 -i \"$OUT\"    # macOS"
