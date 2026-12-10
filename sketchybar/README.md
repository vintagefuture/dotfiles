# sketchybar

Lua-based SketchyBar config. Install with `stow -R sketchybar` from `~/.dotfiles`.
(Stow ignores this README, so it is not linked into `~`.)

## KeePassXC OTP widget

Key icon on the right of the bar. **Left-click** shows the current TOTP code for one
KeePassXC entry in a small popup; **click the code** to copy it and close the popup.
**Right-click** opens KeePassXC. KeePassXC does not need to be running or unlocked.

Files:

| File | In git? | Purpose |
|---|---|---|
| `.config/sketchybar/items/widgets/keepass.lua` | yes | Bar icon and popup |
| `.config/sketchybar/helpers/keepass_otp.sh` | yes | Reads the code via `keepassxc-cli` |
| `~/.config/keepass-otp/config` | **no** | Vault path and entry name (machine-specific) |
| macOS login Keychain | **no** | KeePassXC master password |

Nothing sensitive is in this repo: the vault path, entry name and master password
are all kept locally. Keep it that way — this repo is public.

### Setting it up on a new Mac

1. Install KeePassXC (`brew install --cask keepassxc`) and stow this package.
2. Create the local config (outside the repo, so it can never be committed):

   ```sh
   mkdir -p ~/.config/keepass-otp
   cat > ~/.config/keepass-otp/config <<'CONF'
   KEEPASS_DB="$HOME/path/to/Passwords.kdbx"
   KEEPASS_ENTRY="Title of the entry with the TOTP"
   # KEEPASS_KEYCHAIN_SERVICE="sketchybar-keepassxc"   # optional
   CONF
   chmod 600 ~/.config/keepass-otp/config
   ```

3. Store the master password in the Keychain (it prompts; nothing lands in shell history):

   ```sh
   security add-generic-password -a "$USER" -s sketchybar-keepassxc -w
   ```

4. Reload: `sketchybar --reload`.

### Common changes

- **Master password changed:** `security add-generic-password -U -a "$USER" -s sketchybar-keepassxc -w`
  (`-U` updates the existing item).
- **Different entry or vault:** edit `~/.config/keepass-otp/config`; no reload needed.
- **Remove the stored password:** `security delete-generic-password -a "$USER" -s sketchybar-keepassxc`
- **Popup width:** `popup_width` at the top of `keepass.lua`.

### Troubleshooting

The popup shows a short error; run `~/.config/sketchybar/helpers/keepass_otp.sh; echo $?`
to see the same exit code in a terminal.

| Popup says | Exit | Fix |
|---|---|---|
| no local config | 4 | Create `~/.config/keepass-otp/config` (step 2) |
| no Keychain password | 2 | Store the password (step 3) |
| entry not found | 3 | `KEEPASS_ENTRY` must match the entry title exactly |
| unlock failed | other | Wrong/changed master password, or vault path wrong. If the vault uses a key file or YubiKey, `keepassxc-cli` needs `-k`/`-y` added in the script |

Security trade-off: any process running as you can read the Keychain item with
`security`. Accepted for convenience; delete the item to revert to nothing stored.
