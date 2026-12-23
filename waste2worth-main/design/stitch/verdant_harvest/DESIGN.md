---
name: Verdant Harvest
colors:
  surface: '#e7fff2'
  surface-dim: '#b8e4d0'
  surface-bright: '#e7fff2'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#d1fee9'
  surface-container: '#cbf8e3'
  surface-container-high: '#c6f2dd'
  surface-container-highest: '#c0ecd8'
  on-surface: '#002116'
  on-surface-variant: '#3f4946'
  inverse-surface: '#0d3729'
  inverse-on-surface: '#cefbe6'
  outline: '#6f7976'
  outline-variant: '#bec9c5'
  surface-tint: '#156a5c'
  primary: '#156a5c'
  on-primary: '#ffffff'
  primary-container: '#8cd8c6'
  on-primary-container: '#006052'
  inverse-primary: '#89d5c3'
  secondary: '#186a58'
  on-secondary: '#ffffff'
  secondary-container: '#a3efd8'
  on-secondary-container: '#1f6f5c'
  tertiary: '#8e4e18'
  on-tertiary: '#ffffff'
  tertiary-container: '#ffbb8c'
  on-tertiary-container: '#82440e'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#a5f1df'
  primary-fixed-dim: '#89d5c3'
  on-primary-fixed: '#00201a'
  on-primary-fixed-variant: '#005145'
  secondary-fixed: '#a6f1da'
  secondary-fixed-dim: '#8ad5bf'
  on-secondary-fixed: '#002019'
  on-secondary-fixed-variant: '#005142'
  tertiary-fixed: '#ffdcc5'
  tertiary-fixed-dim: '#ffb784'
  on-tertiary-fixed: '#301400'
  on-tertiary-fixed-variant: '#713700'
  background: '#e7fff2'
  on-background: '#002116'
  surface-variant: '#c0ecd8'
typography:
  display-lg:
    fontFamily: Epilogue
    fontSize: 36px
    fontWeight: '700'
    lineHeight: 44px
  display-lg-mobile:
    fontFamily: Epilogue
    fontSize: 28px
    fontWeight: '700'
    lineHeight: 36px
  headline-lg:
    fontFamily: Epilogue
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
  headline-md:
    fontFamily: Epilogue
    fontSize: 20px
    fontWeight: '600'
    lineHeight: 28px
  headline-sm:
    fontFamily: Epilogue
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  body-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
  label-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
  label-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 10px
    fontWeight: '700'
    lineHeight: 14px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-mobile: 0.75rem
  margin: 1.25rem
  margin-mobile: 1rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

## Brand & Style

The design system establishes a welcoming, purposeful, and authoritative environment for food waste reduction, rescue, and inventory lifecycle tracking. Balancing ecological stewardship with everyday utility, the visual narrative avoids clinical, sterile, or medicinal healthcare tropes, embracing instead an organic, vibrant, and reassuring atmosphere.

The design movement combines **Modern Organic Minimalism** with soft tactile elevation:
- Crisp white structured surfaces float above calming, light mint-tinted viewports.
- Clear structural hierarchy turns potentially overwhelming inventory audits into intuitive, optimistic rescue actions.
- Functional urgency (such as impending expiration dates) is communicated with warm, harvest-inspired amber tones rather than alarming, punitive reds.

## Colors

The palette draws directly from agricultural vitality, fresh produce, and earth-conscious circular living:

- **Primary (`#8CD8C6`)**: A soft mint accent reserved for primary calls-to-action, key redemption flows, progress achievements, and active functional states.
- **Secondary (`#1B6C5A`)**: A deep botanical green used for prominent headlines, structural headers, high-emphasis badge backgrounds, and secondary interactive touchpoints.
- **Tertiary / Warning (`#894A14`)**: A warm harvest brown/orange dedicated to impending food spoilage alerts, urgent rescue windows, and real-time expiration tags without evoking medical distress.
- **Neutral Deep Base (`#406858`)**: An earthy evergreen-slate providing high-contrast readability for primary body text, iconography, and foundational structural markers.
- **Surface Canvas**: `#F5FAF7` serves as the global canvas background, while `#E8F5EF` defines structural groupings, nested modules, and container zones. Pure `#FFFFFF` remains dedicated to elevated actionable cards.

## Typography

Typography balances warmth, editorial distinction, and mobile scanability:

- **Epilogue** delivers distinctive, geometric, and grounded character to all headlines and section banners. Its deliberate weights ground agricultural impact figures and waste metrics.
- **Plus Jakarta Sans** provides open, friendly, and legible performance for inventory lists, timestamps, logs, and interactive UI controls.
- Headings are assigned `#1B6C5A` or `#406858` depending on hierarchy, ensuring contrast against soft mint surfaces while reinforcing natural warmth.

## Layout & Spacing

A mobile-first fluid grid anchors the system, engineered to make single-hand inventory capture and rapid log navigation effortless:

- **Grid Model**: A standard 4-column layout on mobile devices (`<600px`), shifting to an 8-column layout on tablets (`600px–1024px`) and a 12-column layout on desktop dashboards (`>1024px`).
- **Margins & Gutters**: Mobile screens maintain a compact `1rem` outer canvas padding with `0.75rem` gutters between inventory cards. Larger breakpoints expand outer margins to `1.25rem` or `2rem`.
- **Rhythm**: Built on a standard 4px/8px modular base scale (`space-xs` through `space-xl`), ensuring vertical stacks for food items, expiring feeds, and analytics graphs remain scannable and uncluttered.

## Elevation & Depth

Visual hierarchy relies on soft, layered tonal depth that lifts actionable inventory elements off the natural mint foundation:

- **Canvas Tier**: Base screen layout resting on `#F5FAF7` with structural groupings or tab enclosures using `#E8F5EF`.
- **Elevated Cards**: Interactive food items, waste donation summaries, and rescue logs are styled in crisp pure `#FFFFFF` elevated with a tinted ambient drop shadow: `0 4px 16px -2px rgba(64, 104, 88, 0.06), 0 2px 6px -1px rgba(140, 216, 198, 0.04)`.
- **Floating Modals & Sheets**: Floating bottom sheets and action panels utilize deeper elevation: `0 12px 32px -4px rgba(64, 104, 88, 0.12)`.
- **Ghost Borders**: Where subtle separation is required on nested panels, low-contrast borders use a soft green tint: `1px solid rgba(140, 216, 198, 0.2)`.

## Shapes

The shape system adopts a rounded, approachable, and ergonomic language (Scale Level 2):

- **Standard Elements**: Form controls, buttons, status chips, and table cells employ a base border-radius of `0.5rem` (8px).
- **Cards & Modals**: Elevated food rescue cards, camera scan modules, and content enclosures use `rounded-lg` (`1rem` / 16px).
- **Bottom Drawers & Hero Promos**: Primary dashboard highlights and sheet dialogs feature `rounded-xl` (`1.5rem` / 24px) on their top edges.
- **Chips & Badges**: Expiry counters and category indicators use fully pill-shaped styling (`9999px`) to maintain contrast with rectangular inventory tiles.

## Components

### Buttons
- **Primary Action Button**: High-emphasis mint surface (`#8CD8C6`) with deep forest text (`#1B6C5A`), `font-weight: 600`, minimum 48px touch height, and 8px border radius. Hover/active shifts to `#1B6C5A` with white text.
- **Secondary Action Button**: Light mint fill (`#E8F5EF`) with deep forest green text (`#1B6C5A`) and subtle border (`1px solid rgba(140, 216, 198, 0.4)`).
- **Destructive/Discard Button**: Soft tinted warm background with harvest amber typography (`#894A14`) to highlight waste events without clinical alarmism.

### Cards
- Pure `#FFFFFF` background floating over `#F5FAF7`.
- Standard padding of `1rem` (`space-md`), 16px radius (`rounded-lg`), ambient shadow with zero hard border lines.
- Internal item thumbnail or icon positioned left, item metadata centered, and dynamic expiry badge anchored to the upper-right corner.

### Chips & Badges
- **Normal Freshness**: `#E8F5EF` background with `#1B6C5A` label text.
- **Expiring Soon Warning**: Soft amber fill (`#FDF2E9`) with rich harvest amber text (`#894A14`) and an hourglass/clock icon.
- Fully rounded pill radius (`9999px`) with padding `0.25rem 0.75rem`.

### Input Fields
- White (`#FFFFFF`) or ultra-light mint (`#F5FAF7`) backgrounds, 48px standard touch target, `rounded-md` (8px).
- Border: `1.5px solid rgba(140, 216, 198, 0.3)`. Focus state: `1.5px solid #1B6C5A` with a soft outer glow (`0 0 0 3px rgba(140, 216, 198, 0.25)`).
- Leading and trailing iconography uses muted forest green (`#1B6C5A`), featuring botanical and domestic pantry metaphors (leaves, scales, pantry jars, baskets) while excluding any cross, syringe, or medical glyphs.

### Checkboxes & Radio Buttons
- Selected state fills with `#1B6C5A` displaying a white check/dot.
- Unselected state uses an uncolored center with a crisp `2px solid rgba(64, 104, 88, 0.25)` outline.
- Checkboxes maintain a `4px` corner curve; radio buttons are fully circular.

### Lists & Inventory Logs
- Dividerless layout utilizing white elevated cards or alternating soft bands of `#FFFFFF` and `#F5FAF7`.
- Compact items stack with a `0.5rem` (`space-sm`) gap to support fast vertical scanning of food reserves.