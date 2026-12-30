# PSC Windows visual direction

The product owner approved the frosted teal-and-copper design for PSC. Use this comparison screen as the visual reference for future Windows UI work, including Character and Passive Tree.

![Approved PSC frosted-glass Windows comparison concept](psc-windows-glass.png)

## Palette and roles

| Color | Role |
| --- | --- |
| `#0D1B1B` | Deep charcoal-teal shell, navigation rail, gutters, and recessed results |
| `#2C3531` | Graphite base for translucent panels, lifted above the shell |
| `#116466` | Teal selected controls and focus accents |
| `#D9B08C` | Muted copper for headings and fine details |
| `#FFCB9A` | Pale copper for the primary action, such as Apply change |
| `#D1E8E2` | Pale text, baseline and candidate values, and zero deltas |
| `#D88B85` | Muted red for negative deltas |
| `#74BD92` | Muted green for positive deltas |

Keep the shell dark and use clipped, lightly blurred glass with restrained teal edge light on the main panels. Keep copper highlights and faceted detail in the header and primary action. Use opaque smoked glass behind dense data to keep values legible.

## Workspace

- Keep plan, source, scenario, and save controls within reach at the top. Use a compact rail for Character, Compare, Passive Tree, and Economy. The optional Assistant opens on demand.
- In Compare, keep skill groups and equipped gear visible beside the proposed change. Show the baseline selector, baseline and candidate values, signed changes, and Apply, Discard, and Undo actions together.
- Color changes by numerical direction. Keep the plus or minus sign visible, even when the direction has a different practical meaning. For example, lower Mana Cost is still a negative delta. Use explicit labels for empty slots, unavailable data, uncalculated results, and warnings.
- Favor legible text, contrast on every surface, visible keyboard focus, and non-color cues for selection and errors. Keep navigation and screen space for planner tasks.

The current Windows workspace implements the glass shell, character inspection, and working-plan comparison. The comparison mockup also shows destinations and a baseline control that depend on later planner packets. Gear statuses in the mockup are illustrative. The remaining core-state review is part of [P12](../implementation/02-planner.md#p12-apply-the-windows-palette-and-review-core-states).
