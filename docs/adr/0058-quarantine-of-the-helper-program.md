# 0058 – Quarantine of the helper program

**Decision:** The app detects when the copy `~/.devdeck/devdeck-mcp` carries the mark `com.apple.quarantine` (state "blocked") and guides through the setup in steps in the settings: Helper program ready, Release (ready-made `xattr` command to copy), Connect with Claude. The last step is grayed out as long as the file is blocked. "Reset" deletes `~/.devdeck` and reinstalls. The view updates when the app becomes active again.

**Why:** The sandbox marks every file the app writes; macOS then does not start the helper program ("Operation not permitted"), and Claude only reports "Server disconnected".

**Rejected:** The app removes the mark itself (`removexattr` fails in the sandbox with EPERM). `LSFileQuarantineEnabled = false` in the Info.plist (checked: the file is marked anyway).

**Consequences:** After every reinstallation and every update of the copy, the release command is needed once, until the helper program is delivered signed and notarized; then the step is dropped.
