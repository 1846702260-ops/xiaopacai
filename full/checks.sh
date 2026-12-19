#!/usr/bin/env bash
set -euo pipefail
cd upstream
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
check() {
  swiftc -target "$(uname -m)-apple-macosx14.0" "android/src/ios/NanoMuse/NanoMuse$1.swift" "tests/ios/${2:-$1}Checks.swift" -o "$tmp/$1"
  "$tmp/$1"
}
check CrashEvidence
check AnthropicPrompt
check DeviceConversations
check ApprovalGrantTarget ApprovalGrant
check AppLanguage
swiftc android/src/ios/NanoMuse/NanoMuseAnnouncementPolicy.swift android/src/ios/MinisTests/Standalone/AnnouncementChecks.swift -o "$tmp/announcements"
"$tmp/announcements"
