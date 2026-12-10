# 0064 – The `Fernbedienung` ends the talk

Status: accepted. Supplements ADR 0020.

## Context

The page of the `Fernbedienung` (remote control) could only go forward and back. On the last slide "forward" did nothing, and the talk could only be ended with Esc on the Mac. Anyone standing in front of an audience with an iPhone needs the ending in hand.

## Decision

- New command `beenden` (POST only and with a token, like `weiter` and `zurueck`).
- A small "Vortrag beenden" button is always there; on the last slide the large button becomes the one for ending.
- Both open a drawer from the bottom with a countdown (6 seconds). When it runs out, the phone sends the command; "Abbrechen" stops it and has the focus; "Jetzt beenden" takes effect immediately. This instead of a dialog that ties up the hand, and instead of tapping twice, which shows nothing after a mistake.
- Accessible: VoiceOver announces once on opening what is happening; the control panel behind it is locked; with "Reduce Motion" there is no animation.
- The server responds first and then ends, because ending closes all connections.
- The back button is disabled on the first slide.

## Consequences

A mistake ends the talk after 6 seconds if nobody cancels. We accept that; the countdown is large and clear.
