#!/bin/sh
# Sign only the staged install. Development builds must not inherit Accessibility.
set -eu
PATH=/usr/bin:/bin
export PATH
umask 077
helper=$1
installed=$2
keychain=$3
name="Axis Quiet Local Signing"
identifier=local.axis-quiet
fail() { echo "$*" >&2; exit 1; }

# A self-signed certificate is intentionally not a trusted root. Include
# matching identities outside the system trust list, then pin the exact leaf.
identity() {
    listing=$(security find-identity -p codesigning "$keychain") || return 1
    printf '%s\n' "$listing" | awk -v name="\"$name\"" '
        /Matching identities/ { matching=1 }
        /Valid identities only/ { matching=0 }
        matching && index($0, name) { print $2 }'
}

previous=""
if [ -f "$installed" ]; then
    codesign --verify --strict "$installed" || fail "Invalid installed signature."
    previous=$(codesign -d -r- "$installed" 2>&1 | sed -n 's/^designated => //p')
    if [ -z "$previous" ]; then
        # Ad-hoc builds have an implicit per-build cdhash requirement.
        codesign -dv "$installed" 2>&1 | grep -q '^Signature=adhoc$' ||
            fail "Cannot verify the previous Axis Quiet signing identity."
    fi
fi

id=$(identity)
if [ -z "$id" ]; then
    [ -z "$previous" ] || fail "Unlock or restore the original Axis Quiet signing key before upgrading."
    if security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; then
        fail "Axis Quiet certificate exists but its signing key is unavailable."
    fi
    echo "Creating a local Axis Quiet signing identity in your keychain."
    tmp=$(mktemp -d "${TMPDIR:-/tmp}/axis-quiet-sign.XXXXXXXX")
    trap 'rm -rf "$tmp"' EXIT
    trap 'exit 1' HUP INT TERM
    cat > "$tmp/config" <<CONFIG
[req]
distinguished_name=dn
prompt=no
x509_extensions=extensions
[dn]
CN=$name
[extensions]
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
CONFIG
    project=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
    openssl req -config "$tmp/config" -new -x509 -newkey rsa:2048 -nodes -sha256 \
        -days 3650 -keyout /dev/stdout -out "$tmp/cert" |
        openssl rsa -outform der |
        "$project/.build/import-key" "$keychain"
    security import "$tmp/cert" -k "$keychain"
    rm -rf "$tmp"
    trap - EXIT HUP INT TERM
    id=$(identity)
fi
case "$id" in
    *[!a-fA-F0-9]*) fail "Ambiguous Axis Quiet signing identity in Keychain." ;;
esac
[ "${#id}" -eq 40 ] || fail "Missing Axis Quiet signing identity in Keychain."
echo "Approve the codesign request in Keychain if prompted."
codesign --force --options runtime --keychain "$keychain" --sign "$id" --identifier "$identifier" "$helper"
codesign --verify --strict -R="identifier \"$identifier\" and certificate leaf = H\"$id\"" "$helper"
if [ -n "$previous" ]; then
    codesign --verify --strict -R="$previous" "$helper" ||
        fail "The new helper does not match the installed signing identity."
fi
codesign -dv "$helper" 2>&1 | grep -Eq 'flags=0x10000\(runtime\)' ||
    fail "Expected Hardened Runtime."
entitlements=$(codesign -d --entitlements - "$helper" 2>/dev/null)
[ -z "$entitlements" ] || fail "Unexpected helper entitlements."
