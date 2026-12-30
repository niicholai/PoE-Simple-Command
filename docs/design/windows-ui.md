# PSC Windows visual direction

The product owner approved the teal-and-copper direction for PSC. Use this comparison screen as the visual reference for future Windows UI work, including the Character and Passive Tree screens.

![Approved PSC Windows comparison concept](psc-windows-teal-copper.png)

## Palette and roles

| Color | Role |
| --- | --- |
| `#0D1B1B` | Deep charcoal-teal shell, navigation rail, gutters, and recessed results |
| `#2C3531` | Lifted graphite panels with clear separation from the shell |
| `#116466` | Teal selected controls and focus accents |
| `#D9B08C` | Muted copper for headings and fine details |
| `#FFCB9A` | Pale copper for the primary action, such as Apply change |
| `#D1E8E2` | Pale text, baseline and candidate values, and zero deltas |
| `#D88B85` | Muted red for negative deltas |
| `#74BD92` | Muted green for positive deltas |

Keep large surfaces dark with enough contrast to see where navigation, cards, and inset tables begin. Keep the faceted detail in the header and the app mark. Use solid, quiet surfaces behind the data.

## Workspace

- Keep plan, source, scenario, and save controls within reach at the top. Use a compact rail for Character, Compare, Passive Tree, and Economy. The optional Assistant opens on demand.
- In Compare, keep skill groups and equipped gear visible beside the proposed change. Show the baseline selector, baseline and candidate values, signed changes, and Apply, Discard, and Undo actions together.
- Color changes by numerical direction. Keep the plus or minus sign visible, even when the direction has a different practical meaning. For example, lower Mana Cost is still a negative delta. Use explicit labels for empty slots, unavailable data, uncalculated results, and warnings.
- Favor legible text, contrast on every surface, visible keyboard focus, and non-color cues for selection and errors. Keep navigation and screen space for planner tasks.

The mockup shows one populated comparison state. Gear statuses are illustrative. Use real imported state and calculator results in the app. The theme and core-state review are part of [P12](../implementation/02-planner.md#p12-apply-the-windows-palette-and-review-core-states).
