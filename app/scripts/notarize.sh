#!/bin/bash
set -euo pipefail

profile="${NOTARY_PROFILE:-$(git config --local --get scenarisation.notaryProfile 2>/dev/null || true)}"
keychain="${NOTARY_KEYCHAIN-$(git config --local --get scenarisation.notaryKeychain 2>/dev/null || true)}"
options=(--keychain-profile "${profile:-scenarisation-notary}")
if [[ -n "$keychain" ]]; then
    options+=(--keychain "$keychain")
fi
xcrun notarytool submit "$1" "${options[@]}" --wait
