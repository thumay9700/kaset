# ADR-0058: Anchor the Notch Player to the top edge

## Status

Accepted

## Context

The Notch Player should look attached to the screen edge without activating
Kaset or covering the menu bar on either side of the notch.

## Decision

Use one non-activating AppKit panel. Prefer the physical notch derived from
AppKit's auxiliary areas. Otherwise use a centered synthetic pill on the
main screen, capped to the menu bar's height. Artwork and animated bars fit
inside that same footprint and never widen the collapsed hit area.

Place the panel at `.statusBar`, one level above `.mainMenuWindow` on macOS,
so the top can visually merge with the notch or cover the center of the menu
bar. Popup menus remain above it. Resize the actual window on expansion;
anchor the center strip at the top and draw the wider controls below it.

## Consequences

The synthetic pill reserves the center of the bar even if the user's menu
items extend there. The collapsed window does not cover the adjacent menu
items. The waveform reuses the Core Animation equalizer from ADR-0040.
