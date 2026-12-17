# ADR-0058: Keep the Notch Player below the menu bar

## Status

Accepted

## Context

The Notch Player should be available without activating Kaset. Placing an
interactive window across the top of a display can intercept clicks intended
for macOS, especially on displays without a physical notch and when the menu
bar reappears in full-screen Spaces.

## Decision

Use one non-activating AppKit panel and reuse the existing music playback
controls. Prefer a display with a valid physical notch, otherwise use the main
display if synthetic placement is enabled. On a notched display the physical
housing supplies the top of the silhouette; draw and track a narrow black lip
immediately below it. On a display without a notch, place the pill below the
menu bar, reserving its height even when the bar is hidden.

Resize the actual panel on expansion and collapse instead of covering the
menu bar or desktop with a transparent hit area. Use a floating window level
below system menus, and track entry and exit on the panel itself. No global
input monitor or additional permissions are needed.

## Consequences

Hover starts just below the notch rather than inside the physical housing.
The window never needs to take keyboard focus; pointer controls and
accessibility actions reuse the existing player views. The collapsed artwork
and waveform are only mounted while music is playing, with the waveform
reusing the Core Animation equalizer from ADR-0040.
