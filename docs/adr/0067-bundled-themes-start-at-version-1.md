# 0067 – Bundled themes start at version 1

Status: accepted. Supplements ADR 0060.

## Decision

Before the first released version, all bundled themes carry version 1. The values from developer mode have been adopted into the source code, and the saved changes have been reset. The mechanics of developer mode (every change raises the version) remain, are invisible to users and apply from now on to later updates.

## Why

There are no decks from other people with copies yet. A revision count from the development period (for example 205) would only obscure later updates.
