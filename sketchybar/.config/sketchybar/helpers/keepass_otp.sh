#!/bin/bash
# Print "<entry title><TAB><current TOTP>" for a KeePassXC entry.
# Setup and troubleshooting: ~/.dotfiles/sketchybar/README.md
#
# Local settings (not in git): ~/.config/keepass-otp/config
#   KEEPASS_DB=...      path to the .kdbx file
#   KEEPASS_ENTRY=...   title of the entry holding the TOTP
#   KEEPASS_KEYCHAIN_SERVICE=...   optional, default "sketchybar-keepassxc"
# Vault password: macOS login Keychain, generic password for that service.
# Point KEEPASS_DB at a dedicated OTP-only vault, never the main one (see README).
#
# Exit codes: 2 = no Keychain item, 3 = entry not found, 4 = config missing,
#             anything else = keepassxc-cli failure (e.g. wrong password).
CONFIG="${KEEPASS_OTP_CONFIG:-$HOME/.config/keepass-otp/config}"
CLI="/Applications/KeePassXC.app/Contents/MacOS/keepassxc-cli"

[ -r "$CONFIG" ] || exit 4
# shellcheck source=/dev/null
. "$CONFIG"
[ -n "$KEEPASS_DB" ] && [ -n "$KEEPASS_ENTRY" ] || exit 4
SERVICE="${KEEPASS_KEYCHAIN_SERVICE:-sketchybar-keepassxc}"

PW=$(security find-generic-password -a "$USER" -s "$SERVICE" -w 2>/dev/null) || exit 2

# Find the entry's full path (it may sit in a group); match the title exactly.
ENTRY=$(printf '%s\n' "$PW" | "$CLI" search -q "$KEEPASS_DB" "$KEEPASS_ENTRY" 2>/dev/null \
  | awk -v t="$KEEPASS_ENTRY" '{ n = split($0, p, "/"); if (p[n] == t) { print; exit } }')
[ -n "$ENTRY" ] || exit 3

CODE=$(printf '%s\n' "$PW" | "$CLI" show -q -t "$KEEPASS_DB" "$ENTRY" 2>/dev/null | tr -d '[:space:]')
[ -n "$CODE" ] || exit 1
printf '%s\t%s' "$KEEPASS_ENTRY" "$CODE"
