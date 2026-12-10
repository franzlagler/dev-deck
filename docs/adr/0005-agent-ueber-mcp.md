---
status: accepted
---

# Agent via MCP instead of a built-in chat

The agent is Claude in Claude Desktop or Claude Code; Access Deck itself calls no AI API. The app offers its agent tools (with the rule set block and write conflicts from ADR 0002) as a local MCP server. Reason: users should be able to use their regular Claude subscription. A third-party app may not sign in with the claude.ai login, and API usage is never billed through the subscription – the built-in chat (as of `2e85696`) would always have needed a separately paid API key.

Both clients start the same helper program `accessdeck-mcp` from the app bundle and speak MCP over stdio. The helper forwards every tool call to the running app: the app listens only on `127.0.0.1` on a random port and writes the port and a random secret to `~/.accessdeck/verbindung.json` (permissions 0600). Without the secret, every connection is dropped immediately. The app executes calls on the deck in the most recently active window. For this, the sandboxed app has an exception entitlement for exactly this folder as well as the server entitlement.

## Considered Options

- **Built-in chat with an API key** (ADR 0002 in its first version): rejected, because it cannot use the subscription.
- **Unix socket in `~/.accessdeck/`**: rejected, because the sandbox forbids binding a socket outside the app container (`EPERM`), even with a folder exception. Inside the container, macOS would block or prompt for the client's access to another app's data.
- **Apple Events**: rejected, because macOS attributes the automation permission to the launching client (e.g. Claude Desktop) and can silently deny it without a matching entry in the client.
- **Local TCP port without a secret**: rejected, because any process of any user could talk to it.

## Consequences

The chat is not in the Access Deck window but in Claude Desktop or Claude Code (e.g. in split view next to it). Without the app running there is no agent; the helper then tries to start it. Programs of the same user can read the connection file and use the tools as well – the same trust boundary within which Claude Code has file access anyway. Replaces the section on the connection in ADR 0002; its rules for writes remain in force.
