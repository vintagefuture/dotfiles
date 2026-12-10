# sketchybar

Lua-based SketchyBar config. Install with `stow -R sketchybar` from `~/.dotfiles`.
(Stow ignores this README, so it is not linked into `~`.)

## KeePassXC OTP widget

Key icon on the right of the bar. **Left-click** shows the current TOTP code for one
KeePassXC entry in a small popup; **click the code** to copy it and close the popup.
**Right-click** opens KeePassXC. KeePassXC does not need to be running or unlocked.

### How it is put together

The widget does **not** touch the main password vault. It reads a small, dedicated
**OTP-only vault** that holds a single entry with just the TOTP secret (no password).
That vault's own password, which is random and used nowhere else, is in the macOS Keychain.

| Thing | Where | In git? |
|---|---|---|
| Bar icon and popup | `.config/sketchybar/items/widgets/keepass.lua` | yes |
| Reads the code via `keepassxc-cli` | `.config/sketchybar/helpers/keepass_otp.sh` | yes |
| Vault path and entry name | `~/.config/keepass-otp/config` | **no** |
| OTP-only vault | `~/.local/share/keepass-otp/otp.kdbx` (local, not synced) | **no** |
| OTP-only vault's password | login Keychain, service `sketchybar-keepassxc` | **no** |
| Main vault and its master password | wherever you keep them; **never** stored for this widget | **no** |

This repo is public: keep all of the "no" rows out of it.

### Why a separate vault (read before "simplifying" this)

The Keychain item is readable silently by anything running as you: any script or
package can run `security find-generic-password -s sketchybar-keepassxc -w`. If that
item held the **main** master password, one malicious script plus the synced `.kdbx`
would expose every credential. With the OTP-only vault, a leak exposes only the AWS
TOTP seed, and an attacker would still need the AWS password, which stays in the main
vault. So: never put the main master password in the Keychain for this widget.

### Setting it up on a new Mac

1. Install KeePassXC (`brew install --cask keepassxc`) and stow this package.
2. Create the OTP-only vault in the KeePassXC app: **Database → New Database**, save it
   as `~/.local/share/keepass-otp/otp.kdbx`, and give it a long random password
   (generate one; you will not type it day to day).
3. In that vault, add an entry titled e.g. `AWS MFA` with **no password**, then
   **Entry → TOTP → Set up TOTP** and paste the secret. Get the secret from the main
   vault's entry (**Entry → TOTP → Set up TOTP** shows it there) or re-enrol MFA in AWS.
   Lock and close the vault.
4. Create the local config (outside the repo):

   ```sh
   mkdir -p ~/.config/keepass-otp
   cat > ~/.config/keepass-otp/config <<'CONF'
   KEEPASS_DB="$HOME/.local/share/keepass-otp/otp.kdbx"
   KEEPASS_ENTRY="AWS MFA"   # must match the entry title exactly
   # KEEPASS_KEYCHAIN_SERVICE="sketchybar-keepassxc"   # optional
   CONF
   chmod 600 ~/.config/keepass-otp/config
   ```

5. Store the **OTP vault's** password (it prompts; nothing lands in shell history):

   ```sh
   security add-generic-password -U -a "$USER" -s sketchybar-keepassxc -w
   ```

6. Reload: `sketchybar --reload`, then click the icon.

### Common changes

- **Open the OTP vault in the app** (e.g. to change the TOTP secret): copy its password with
  `security find-generic-password -a "$USER" -s sketchybar-keepassxc -w | pbcopy`, then
  open `~/.local/share/keepass-otp/otp.kdbx` in KeePassXC.
- **Changed the OTP vault's password:** `security add-generic-password -U -a "$USER" -s sketchybar-keepassxc -w`
  (`-U` updates the existing item). Changing the *main* vault's password needs nothing here.
- **AWS MFA re-enrolled:** update the TOTP in the OTP vault (and in the main vault if you keep a copy there).
- **Different entry:** edit `~/.config/keepass-otp/config`; no reload needed.
- **Backup:** the OTP vault is local only. The main vault still holds the same TOTP secret, so a
  lost Mac means rebuilding via the steps above. If you ever remove the TOTP from the main
  vault, back up `otp.kdbx` (and its password) somewhere else first, or you risk losing AWS access.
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
| unlock failed | other | Keychain password does not match the OTP vault, or `KEEPASS_DB` is wrong. If the vault uses a key file or YubiKey, add `-k`/`-y` to the `keepassxc-cli` calls in the script |

Residual risk: anything running as you can still read the OTP vault's password and
generate AWS codes. That alone does not get into AWS without the AWS password. If you
suspect the Mac was compromised, delete the Keychain item, then re-enrol AWS MFA.
