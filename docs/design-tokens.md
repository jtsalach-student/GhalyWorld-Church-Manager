# Design Tokens & Visual Specification Lock

**Foundation:** Cobalt Clarity (Option A) with Appendix B Sections 13–14 refinements (Spatial grouping, bounded Glassmorphism chrome, Soft Neumorphic tactile primary feedback, and Floating Glass Bottom Navigation).

## 1. Colour System & Verified Token Contrast

| Token | Hex / Value | Role | Paired Contrast Check |
|---|---|---|---|
| `canvas` | `#F7F9FC` | Primary app background | — |
| `surface` | `#FFFFFF` | Working cards, tables, forms, drawers | — |
| `surfaceSubtle` | `#F1F5F9` | Table headers, secondary containers | — |
| `textPrimary` | `#16243A` | Headings, values, primary body text | `14.78:1` on `canvas`, `15.54:1` on `surface` |
| `textSecondary` | `#526176` | Metadata, helper text, secondary labels | `5.98:1` on `canvas`, `6.29:1` on `surface` |
| `divider` | `#D9E1EC` | Thin structural dividers (not sole control border) | — |
| `controlBoundary` | `#7B8BA3` | Input/control outlines (`>= 3:1` non-text) | `3.46:1` on `surface` |
| `primary` | `#1D4ED8` | Primary CTA, selected nav icon/label, active links | `6.70:1` white text on primary; `6.70:1` on white |
| `primaryHover` | `#1E40AF` | Hover/pressed state for primary CTA | `8.59:1` white on hover |
| `primaryTint` | `#EFF6FF` | Selected backgrounds and active chip tint | — |
| `focusRing` | `#2563EB` | Keyboard focus ring with 2px offset | `4.90:1` on `canvas` |
| `successText` / `successBg` | `#166534` / `#F0FDF4` | Confirmed completion, synced, balanced | `6.81:1` |
| `warningText` / `warningBg` | `#854D0E` / `#FFFBEB` | Due soon, incomplete data, needs review | `6.61:1` |
| `dangerText` / `dangerBg` | `#B91C1C` / `#FEF2F2` | Overdue, error, destructive confirm | `5.91:1` |
| `infoText` / `infoBg` | `#1E40AF` / `#EFF6FF` | Pending sync, queued, status context | `8.01:1` |

*Semantic rule:* Normal financial expenses do NOT get danger/red styling; missed meetings do NOT turn a member profile red. Semantic colours denote task/system states with accompanying written labels and icons.

## 2. Typography, Spacing & Radii

- **Font:** `Inter` with system sans fallback; tabular numerals (`fontFeatures: [FontFeature.tabularFigures()]`) for currency amounts, counts, deadlines, and aligned table columns.
- **Scale:** `14` supporting, `16` body/input (`1.5` line height), `18` large body, `24` section title, `32` page title, `40` phone landing hero, `64` desktop landing hero.
- **Spacing scale:** `4, 8, 12, 16, 24, 32, 48, 64, 96`.
- **Radii:** `8` controls, `12` panels/cards, `16` dialogs/sheets, full pill (`height / 2`) for status badges and the floating glass bottom navigation capsule.
- **Iconography:** Single `lucide_icons_flutter` outline family (`20–24 px`), always paired with visible text labels on primary navigation and actions.

## 3. Floating Glass Bottom Navigation (Mobile Compact `< 600px`)

- **Destinations (fixed order):** `Today`, `People`, `Activities`, `Messages`, `More` (`Care`, `Church Metrics`, `Finances`, `Branches`, `Administration` surfaced cleanly inside `More` and `Today`).
- **Geometry:** `16 px` horizontal inset, `76–84 px` starting height (grows cleanly on large text scaling rather than clipping), `>= 48 x 48` hit area per destination, safe-area clearance above system home indicator, and automatic scroll-content bottom padding.
- **Material & Fallback:** `94%` white backing (`rgba(255,255,255,0.94)`), bounded `14 px` backdrop blur, subtle `#D9E1EC` border, top highlight, soft shadow. When OS Reduce Transparency or in-app `Reduce visual effects` is active, switches to `100%` opaque `#FFFFFF` with identical shape and borders.
- **Motion (260 ms single icon bounce):**
  - `0 ms`: Route and selected state update immediately; icon at `(0, scale 1.00)`.
  - `90 ms`: Newly selected icon lifts `-4 px`, scales `1.08`. Active dot moves in `190 ms` ease-out.
  - `175 ms`: Icon settles slightly past baseline `+1 px`, scale `0.99`.
  - `260 ms`: Icon rests at `(0, scale 1.00)`.
  - Labels and capsule stay completely still. Fast taps interrupt the prior animation cleanly; re-tapping the active tab does NOT replay the bounce.
  - `OS Reduce motion` or in-app `Reduce motion`: disables icon bounce, scale, and travelling dot movement immediately while keeping selection clarity.
- **Visibility rules:** Hidden when the soft keyboard is open during form/message input and hidden inside dedicated live-meeting screens (`V02`).

## 4. Motion & Skeleton Rules

- **Timings:** Button press `100–120 ms` (`0.98` scale in normal motion, colour-only in reduced motion); tab/filter fade `160–200 ms`; row updates `180–220 ms` (`4–8 px`); drawers `260–320 ms`; dialogs `200–260 ms`; routes `200–280 ms`; landing hero once `350–450 ms`.
- **Skeletons:** Only appear after `>= 150 ms` genuine loading; never flash on instant cache hits; preserve layout geometry; `ExcludeSemantics` on placeholder shapes with a single polite `"Loading…"` region announcement; static in reduced-motion; transition to slow-load status/retry after `~5 s`; replaced by error/retry on failure. Never render fake `GHS 0.00` or `0%` placeholders.
