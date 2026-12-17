# ADR-0058: Anchor the Notch Player to the top edge

## Status

Accepted

## Context

The Notch Player should look attached to the screen edge without activating
Kaset or covering the menu bar on either side of the notch.

## Decision

Use one non-activating AppKit panel. Prefer the physical notch derived from
AppKit's auxiliary areas. Otherwise use a centered synthetic pill on the
main screen, capped to the menu bar's height. Artwork and the waveform expand the collapsed silhouette by 28 points on
each side while enabled and playing.

Place the panel at `.statusBar`, one level above `.mainMenuWindow` on macOS,
so the top can visually merge with the notch or cover the center of the menu
bar. Popup menus remain above it. Use a fixed transparent panel with room for the expanded shape and shadow.
Animate one silhouette with SwiftUI springs rather than resizing the AppKit
window. Use local and global mouse-only monitors with one-shot hover
checks; there is no polling or per-frame cursor sampling. Hit testing uses
both endpoint silhouettes until SwiftUI reports that the spring has settled.

## Consequences

The synthetic pill can overlap menu items that reach the center. Outside
the black silhouette, the transparent panel is normally click-through.
An in-progress seek keeps mouse capture; collapse does not resize or
order out the window. The waveform reuses the Core Animation equalizer
from ADR-0040.