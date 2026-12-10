# Dev Deck

![A title slide: Accessible slides for developers](docs/images/hero.png)

**Dev Deck** is a native macOS app for building presentations that puts accessibility and convenience first. You write them in a language you already know: HTML and CSS. Build slides by hand or together with an AI agent over MCP, strictly opt-in. Set up for Claude Desktop and Claude Code.

## Why

Most presentation tools make you pick. The familiar ones are convenient but closed: code often ends up as a screenshot, and accessibility is an afterthought. The code-based ones are open but unopinionated: every decision is yours, and nothing guides you.

Dev Deck takes the best of both: the convenience of a live preview and a gallery of ready-made elements, and the openness of real HTML and a theme editor you shape yourself. And it guides you where it matters.

## Accessibility is built in

The built-in elements come with the right semantics, and the app checks everything else.

A chart is a table with a caption and header cells: the app draws the picture, a screen reader reads the data.

![The markup of a chart: a table with caption and header cells](docs/images/chart-markup.png)

![The same table, drawn as a bar chart](docs/images/chart-result.png)

A flow is an ordered list, a hierarchy is nested lists, and code stays text, colored by your theme.

Pick a text color that's too pale and the theme editor shows you the contrast ratio before you ever use it. Forget the alt text on an image and you get a finding while you write, not a complaint after the talk. A rule set based on WCAG 2.1 AA checks every change, and when an AI agent writes the slide, a violation means the change is rejected.

## Make it yours

Every deck starts from a theme. Themes are plain CSS tokens (colors, type, spacing, chart colors), and the theme editor lets you change them with a live preview. The seven built-in themes (Hell, Dunkel, Use Case, Terminal, Studio, Weich, Signal) are a starting point, not a cage. Inter and JetBrains Mono ship with the app, so every install and every export looks the same.

![The same chart slide in several themes](docs/images/themes.png)

## Export

HTML export is accessible. PDF export is not: a PDF made from slides loses the structure the rest of this page is about.

## Install

Requires macOS 26 on Apple silicon, Xcode and XcodeGen. The app is built from source, so macOS doesn't block it as an unsigned download:

```bash
brew install xcodegen
scripts/installieren.sh
```

The script builds a release version and installs it to `~/Applications`. To work on the code in Xcode instead, run `xcodegen generate` and open `DevDeck.xcodeproj`.

The core logic lives in a Swift package, `Core`, and is tested with Swift Testing:

```bash
cd Core && swift test
```

## Connect an agent

Off by default. In Settings ▸ Agent, allow access; the app then installs a small helper to `~/.devdeck/devdeck-mcp`. macOS marks files an app writes from its sandbox as quarantined and refuses to start them, so Settings shows one `xattr` command to run once in the Terminal. Setup for Claude Desktop and Claude Code: [docs/agent-einrichten.md](docs/agent-einrichten.md) (German).

## Status

Private beta, version 0.9.0. Known gaps: [docs/beta-0.9-bekannte-luecken.md](docs/beta-0.9-bekannte-luecken.md).

## Privacy

Dev Deck makes no outbound network connections. The only listeners are the local remote control and the local MCP server, and both are off unless you turn them on.

## License

Free to use for everyone, but not for sale: [Apache License 2.0 with the Commons Clause](LICENSE). You may use, read and change the code, including at work, but you may not sell it or a service built on it. This is source-available, not open source in the OSI sense. Bundled fonts and libraries keep their own licenses: see [THIRD-PARTY.md](THIRD-PARTY.md).
