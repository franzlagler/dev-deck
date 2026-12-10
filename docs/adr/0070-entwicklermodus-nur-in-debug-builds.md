# 0070 – Developer mode only in debug builds

Status: accepted. Changes ADR 0060.

## Decision

The developer mode of the themes (ADR 0060) is possible only in debug builds. In the shipped app (release) it is neither visible nor effective, even if `themesEntsperrt` is set via `defaults write`, and saved changes to the bundled themes are ignored at startup.

## Why

It is a tool for development. People who use the app should not change bundled themes by accident, and saved differences should never distort the look of the themes.
