---
name: INISIATOR
colors:
  surface: '#f9f9f9'
  surface-dim: '#dadada'
  surface-bright: '#f9f9f9'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f3f3f3'
  surface-container: '#eeeeee'
  surface-container-high: '#e8e8e8'
  surface-container-highest: '#e2e2e2'
  on-surface: '#1a1c1c'
  on-surface-variant: '#47464a'
  inverse-surface: '#2f3131'
  inverse-on-surface: '#f0f1f1'
  outline: '#78767b'
  outline-variant: '#c8c5ca'
  surface-tint: '#5f5e60'
  primary: '#000000'
  on-primary: '#ffffff'
  primary-container: '#1c1b1d'
  on-primary-container: '#858386'
  inverse-primary: '#c8c6c8'
  secondary: '#5d5e66'
  on-secondary: '#ffffff'
  secondary-container: '#e3e1ec'
  on-secondary-container: '#63646c'
  tertiary: '#000000'
  on-tertiary: '#ffffff'
  tertiary-container: '#00210a'
  on-tertiary-container: '#339650'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#e5e1e4'
  primary-fixed-dim: '#c8c6c8'
  on-primary-fixed: '#1c1b1d'
  on-primary-fixed-variant: '#474649'
  secondary-fixed: '#e3e1ec'
  secondary-fixed-dim: '#c6c5cf'
  on-secondary-fixed: '#1a1b22'
  on-secondary-fixed-variant: '#46464e'
  tertiary-fixed: '#95f8a7'
  tertiary-fixed-dim: '#79db8d'
  on-tertiary-fixed: '#00210a'
  on-tertiary-fixed-variant: '#005323'
  background: '#f9f9f9'
  on-background: '#1a1c1c'
  surface-variant: '#e2e2e2'
typography:
  display-lg:
    fontFamily: Space Grotesk
    fontSize: 36px
    fontWeight: '700'
    lineHeight: 40px
    letterSpacing: -0.02em
  display-lg-mobile:
    fontFamily: Space Grotesk
    fontSize: 28px
    fontWeight: '700'
    lineHeight: 32px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Space Grotesk
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
    letterSpacing: -0.01em
  headline-md:
    fontFamily: Space Grotesk
    fontSize: 20px
    fontWeight: '600'
    lineHeight: 28px
  headline-sm:
    fontFamily: Space Grotesk
    fontSize: 16px
    fontWeight: '600'
    lineHeight: 24px
  body-lg:
    fontFamily: JetBrains Mono
    fontSize: 15px
    fontWeight: '400'
    lineHeight: 22px
  body-md:
    fontFamily: JetBrains Mono
    fontSize: 13px
    fontWeight: '400'
    lineHeight: 20px
  body-sm:
    fontFamily: JetBrains Mono
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 18px
  label-lg:
    fontFamily: JetBrains Mono
    fontSize: 13px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: JetBrains Mono
    fontSize: 11px
    fontWeight: '500'
    lineHeight: 14px
    letterSpacing: 0.04em
spacing:
  gutter: 0.75rem
  margin: 1rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

## Brand & Style

This design system embodies an architectural, Swiss-brutalist receipt aesthetic tailored for Indonesian university students managing personal finance, budgeting, shopping lists, split-bills, and recurring subscriptions. It strips away decorative clutter in favor of a stark, high-precision financial instrument that feels like a crisp, printed ledger.

- **Target Audience:** Indonesian university students (mahasiswa) who need fast, transparent, and distraction-free control over daily expenses, shared kos/hangout bills, and monthly budgets.
- **Emotional Response:** Clarity, discipline, and control. Every screen reads like an authoritative financial statementâ€”calm, objective, and immediately scannable.
- **Design Style:** Swiss Minimalism fused with Brutalist precision. Sharp 90-degree corners, hairline 1px structural grids, high-contrast monochrome ink, and monospaced tabular figures create an unapologetically functional, receipt-like rhythm.

## Colors

The palette is strictly high-contrast monochrome, anchored by a pure white canvas and deep carbon black ink, with semantic accents reserved exclusively for financial status.

- **Canvas & Surfaces:** Pure crisp white (`#FFFFFF`) serves as the primary background, paired with subtle off-white (`#FAFAFA`) for grouped containers, receipt blocks, and secondary surfaces.
- **Ink Hierarchy:** Deep carbon black (`#09090B`) is used for primary headlines, currency figures, and primary CTAs. Neutral slate (`#71717A`) handles secondary metadata, timestamps, and helper labels.
- **Structural Borders:** Crisp 1px hairline borders (`#E4E4E7`) define all containers, dividers, and table rows.
- **Semantic Accents (Used Sparingly):**
  - **Safe / Income (`#15803D` Forest Green):** Positive cashflow, remaining budget within safe limits, settled split-bills.
  - **Warning / H-3 Due (`#D97706` Amber):** Upcoming subscription renewals (H-3) or budgets approaching their limit.
  - **Overbudget / Expense (`#DC2626` Vermilion Red):** Overspent categories, overdue split-bills, or negative balances.

## Typography

The typographic system pairs sharp geometric headlines (`Space Grotesk`) with monospaced tabular data (`JetBrains Mono`) to reinforce the Swiss-brutalist receipt aesthetic.

- **Hero & Currency Figures:** Use `Space Grotesk` with `tabular-nums` enabled for large IDR/Rp balances (`display-lg` / `display-lg-mobile`) so digits align cleanly without horizontal jitter.
- **UI, Receipts & Data:** `JetBrains Mono` governs all body copy, transaction rows, split-bill breakdowns, and timestamps, ensuring strict vertical alignment across columns.
- **Language & Tone:** All UI copy is written in concise, natural Bahasa Indonesia (e.g., *"Sisa Anggaran"*, *"Bagi Tagihan"*, *"Langganan Aktif"*, *"Daftar Belanja"*). Avoid verbose sentences; favor direct, scannable labels.

## Layout & Spacing

This design system uses a **fluid 4-column mobile grid** with `16px` (`1rem`) outer margins and `12px` (`0.75rem`) gutters, scaling to an 8-column tablet grid and 12-column desktop grid with `24px` margins.

- **Rhythm:** Generous internal padding prevents dense financial data from feeling cramped. Cards and receipt blocks use `16px` (`space-md`) or `24px` (`space-lg`) internal padding.
- **Section Separation:** Use `24px` (`space-lg`) to `32px` (`space-xl`) vertical gaps between distinct functional blocks (e.g., separating the monthly budget summary from the transaction ledger).
- **Compact Lists:** Transaction items and shopping list rows use `8px` (`space-sm`) vertical padding with 1px hairline dividers between rows.

## Elevation & Depth

This design system is strictly flat. **No drop shadows, blurs, or ambient elevations are permitted.**

- **Low-Contrast Outlines & Hairlines:** Visual hierarchy is established through 1px solid hairline borders (`#E4E4E7`) and subtle surface shifts between pure white (`#FFFFFF`) and off-white (`#FAFAFA`).
- **Active & Focus States:** Interactive focus or selected states are communicated by shifting the 1px border from `#E4E4E7` to deep carbon black (`#09090B`) or inverting the surface to `#09090B` with `#FFFFFF` ink.

## Shapes

Every element in this design system enforces a strict **0px border-radius** (`roundedness: 0`).

- **Zero Exceptions:** Buttons, cards, input fields, badges, progress bars, checkboxes, chips, and modal sheets must all have sharp 90-degree corners.
- **Architectural Precision:** Sharp edges reinforce the physical metaphor of a printed thermal receipt and a structured architectural grid.

## Components

All components adhere to 0px border-radius, 1px hairline borders (`#E4E4E7`), and generous touch-friendly padding.

- **Buttons:**
  - Minimum height of `48px` to `52px` with `14px 24px` padding.
  - **Primary CTA:** Solid `#09090B` background, `#FFFFFF` text, uppercase or bold `JetBrains Mono` label.
  - **Secondary / Ghost:** `#FFFFFF` background, `1px solid #E4E4E7` border, `#09090B` text.
- **Badges, Tags & Chips:**
  - Strictly rectangular (`0px` radius) with `8px 14px` padding and single-line `nowrap` text.
  - Semantic variants use tinted backgrounds or 1px semantic borders with `#15803D` (Aman), `#D97706` (Jatuh Tempo H-3), or `#DC2626` (Melebihi Batas).
- **Cards & Receipt Blocks:**
  - `#FFFFFF` or `#FAFAFA` surface with `1px solid #E4E4E7` border and `16px` (`space-md`) padding.
  - Split-bill and subscription cards use a dashed or solid 1px horizontal divider to separate line items from the total (`Total Tagihan`).
- **Input Fields:**
  - `48px` minimum height, `#FFFFFF` background, `1px solid #E4E4E7` border, shifting to `1px solid #09090B` on focus. Currency inputs prefix `Rp` in muted `#71717A` monospace.
- **Checkboxes & Radio Buttons:**
  - Sharp `18px Ã— 18px` squares (`0px` radius) with `1px solid #09090B` border. Checked state fills solid `#09090B` with a crisp `#FFFFFF` checkmark. Used heavily in *Daftar Belanja* (Shopping List) and *Bagi Tagihan* (Split-Bill) participant selection.
- **Progress Bars:**
  - Sharp rectangular tracks (`8px` height, `#FAFAFA` background, `1px solid #E4E4E7` border) with a solid fill (`#09090B` default, `#D97706` at 80%+, `#DC2626` at 100%+).