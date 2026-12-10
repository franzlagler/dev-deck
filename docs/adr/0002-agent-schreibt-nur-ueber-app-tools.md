---
status: accepted – connection via the Messages API replaced by ADR 0005
---

# Agent writes only through the app's tools

The app talks to the Anthropic Messages API directly (the user's API key in the Keychain) and lets the agent change the deck exclusively through its own tools. Every write is checked against the rule set (Regelwerk) and for broken references (Verweisfehler); if it produces a finding (Befund), it is rejected and the agent corrects it itself. Only this guarantees that agent changes are accessible.

The deck stays editable for the user during an agent task (Agent-Auftrag), and agent changes have no undo of their own. So that concurrent changes by the user are never silently lost, the write tools follow the pattern of Claude Code: the agent may write a slide only if it has read its current state, and prefers to change it by replacing an exact text passage. If the state or the text passage no longer matches, that is a write conflict (Schreibkonflikt): the write attempt is rejected, and the agent reads again.

## Considered Options

- **Claude Code / Agent SDK as an external process**: would write the files in the package directly and thereby bypass the check; would also need a Node or Python runtime next to the native app.
- **MCP server in the app for external Claude clients**: conceivable for later, since it can offer the same tools including the check to the outside – but not as the only connection, because the chat is supposed to live in the app.
- **Lock the deck during an agent task** and bundle the task as one undo step: rejected, because the user wants to keep working in parallel without waiting.
- **Last writer wins**: rejected, because user changes would be silently lost without undo.

## Consequences

Users need their own Anthropic API key; a Claude subscription alone is not enough. Agent changes can only be reverted by another change – manually or by a task to the agent.
