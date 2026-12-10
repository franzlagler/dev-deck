# 0060 – Changing the bundled themes in developer mode

**Decision:** Supplements ADR 0025. The bundled themes (Light, Dark, Paper, Terminal, Studio, Soft) stay locked for users. Whoever wants to fine-tune them turns on developer mode (`defaults write com.example.devdeck themesUnlocked -bool YES`, hidden, not in the settings). Then they can be changed in the theme editor, with an orange bar "Copy changes" and "Reset to original".

Only the **difference from the original** (values, removed values, design options, backgrounds) is stored, in the settings (`themeChanges`). It lies over the values in the source code and applies to all views, even when the mode is off again: the theme is then locked again but has the new values. Every change raises the theme's version, so that decks with a copy are offered the update.

**Why:** The fixed themes live in the source code; their values can be changed only there. For tuning colors and design, switching between editor and source code is too slow. The difference instead of a full copy keeps the change small and transferable.

**Consequences:** "Copy changes" delivers the changed tokens as text; the source code is adjusted from it (version bump, test "Bundled themes"), afterwards "Reset to original". Rejected: unlocking the themes for everyone (users would lose the fixed form) and a full copy per theme (too large, unwieldy).
