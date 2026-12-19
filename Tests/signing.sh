#!/bin/sh
# Optional macOS integration test. Approve the temporary key when prompted.
set -eu
cd "$(dirname "$0")/.."
make check
umask 077
work=$(mktemp -d "${TMPDIR:-/tmp}/axis-quiet-test.XXXXXXXX")
keychain="$work/test.keychain-db"
trap 'security delete-keychain "$keychain" >/dev/null 2>&1 || true; rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
security create-keychain -p "$(uuidgen)" "$keychain"
cp .build/axis-quietd "$work/first"
cp .build/quiet-tests "$work/second"
sh scripts/sign-helper.sh "$work/first" .build/axis-quietd "$keychain"
sh scripts/sign-helper.sh "$work/second" "$work/first" "$keychain"
requirement() {
    codesign -d -r- "$1" 2>&1 | sed -n 's/^designated => //p'
}
first=$(requirement "$work/first")
[ -n "$first" ] && [ "$first" = "$(requirement "$work/second")" ] || exit 1
"$work/second"
if sh scripts/sign-helper.sh "$work/second" "$work/first" "$work/missing.keychain-db"; then
    echo "Unexpectedly signed an upgrade with a missing keychain." >&2
    exit 1
fi
cp "$work/first" "$work/invalid"
printf 'bad' >> "$work/invalid"
if sh scripts/sign-helper.sh "$work/second" "$work/invalid" "$keychain"; then
    echo "Unexpectedly accepted an invalid previous signature." >&2
    exit 1
fi
echo "Signing checks passed"
