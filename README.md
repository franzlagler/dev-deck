# Dev Deck

![Dev Deck: slide list, live preview and HTML editor](docs/images/hero.png)

**Accessible slides, written in HTML.** Dev Deck is a native macOS app for presentations that feel like coding, just without all the heavy lifting. You write plain HTML and CSS on top of a framework that takes care of the essentials: ready-made elements, themes made of design tokens, and a rule set that keeps every slide accessible.

- **A framework, not a blank page.** Pick elements from a gallery, style them with classes, and shape the whole look in a theme editor. Code stays text, charts are tables, and images are kept for where they really matter.
- **Accessibility while you write.** A rule set based on WCAG 2.1 AA checks every change, so problems show up while you type, not after the talk.
- **Works with Claude, but only if you want it to.** Build slides together with an AI agent over MCP (Claude Desktop and Claude Code). Off by default, and a violation means the agent's change is rejected.

## Findings while you write

Forget the alt text, pick a pale color, or put text on a busy image: the app tells you right away, with the reason and a way to fix it.

![A finding while you write: the app asks you to check text on an image](docs/images/findings.png)

## Themes you shape yourself

Every deck starts from a theme: colors, type, spacing and chart colors as plain CSS tokens, with a live preview. Seven are built in (Light, Dark, Use Case, Terminal, Studio, Soft, Signal), and Inter and JetBrains Mono ship with the app, so every machine and every export looks the same.

![The theme editor with a live preview](docs/images/theme-editor.png)

## Export

Export your deck as an accessible web document: the HTML keeps the structure of your slides and runs offline in any browser. A PDF export is offered too, but it is not accessible.

![The share dialog: HTML export marked as the accessible version, PDF next to it](docs/images/export.png)

## Install

Requires macOS 26 or higher on Apple silicon, plus Xcode and XcodeGen. It is built from source, so macOS doesn't block it as an unsigned download:

```bash
brew install xcodegen
scripts/install.sh
```

To connect an agent, see [docs/agent-setup.md](docs/agent-setup.md).

## Status

Private beta, version 0.9.0. Known gaps: [docs/beta-0.9-known-gaps.md](docs/beta-0.9-known-gaps.md).

## Privacy

No outbound network connections. The only listeners are the local remote control and the local MCP server, both off unless you turn them on.

## License

Free to use, not for sale: [Apache 2.0 with the Commons Clause](LICENSE), source-available. Third-party licenses: [THIRD-PARTY.md](THIRD-PARTY.md).
