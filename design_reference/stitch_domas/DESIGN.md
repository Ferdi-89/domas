---
name: "DOMAS"
description: "Minimalist, Google-inspired personal finance design system for university students featuring crisp light surfaces, vibrant semantic accents, and tabular numeric clarity."
---

## Overview

DOMAS is a personal finance companion built for university students in Indonesia. The visual language pairs a calm, high-clarity light canvas with Google-inspired vibrant accents so students can scan balances, cash flow, and monthly budgets in seconds without financial overwhelm.

The design style is **Minimalist Modern**: generous whitespace, zero heavy drop shadows, subtle 1px hairline borders, soft rounded corners, and strict typographic hierarchy with tabular numerals for Rupiah (`Rp`) amounts.

## Colors

The palette anchors on a clean light canvas (`#F8F9FA`) and pure white cards (`#FFFFFF`) with crisp neutral ink (`#202124` primary, `#5F6368` secondary) and subtle `#E8EAED` borders. Vibrant Google-inspired accents (`#4285F4`, `#34A853`, `#EA4335`, `#FBBC04`) and their soft tinted containers (`#E8F0FE`, `#E6F4EA`, `#FCE8E6`, `#FEF7E0`) communicate financial meaning at a glance:

- **Google Blue (`#4285F4` / `#1A73E8` interactive):** Primary actions, total balance hero card, and navigation focus.
- **Google Green (`#34A853` / `#137333` text):** Income, inflows, and healthy budgets (<80% used).
- **Google Red (`#EA4335` / `#C5221F` text):** Expenses, outflows, and over-budget alerts (100%).
- **Google Yellow (`#FBBC04` / `#B06000` text):** Warnings, approaching budget limits (80â€“99%), and reminders.

```yaml
colors:
  google-blue: "#4285F4"
  google-green: "#34A853"
  google-red: "#EA4335"
  google-yellow: "#FBBC04"
  tint-blue: "#E8F0FE"
  on-tint-blue: "#174EA6"
  tint-green: "#E6F4EA"
  on-tint-green: "#137333"
  tint-red: "#FCE8E6"
  on-tint-red: "#C5221F"
  tint-yellow: "#FEF7E0"
  on-tint-yellow: "#AB5E00"
  surface: "#F8F9FA"
  surface-card: "#FFFFFF"
  surface-subtle: "#F1F3F4"
  on-surface: "#202124"
  on-surface-variant: "#5F6368"
  outline: "#DADCE0"
  outline-variant: "#E8EAED"
  primary: "#1A73E8"
  on-primary: "#FFFFFF"
  primary-container: "#E8F0FE"
  on-primary-container: "#174EA6"
  secondary: "#137333"
  on-secondary: "#FFFFFF"
  error: "#D93025"
  on-error: "#FFFFFF"
  success: "#137333"
  on-success: "#FFFFFF"
  warning: "#B06000"
  on-warning: "#FFFFFF"
```

## Typography

DOMAS uses **Rubik** for headings and hero balances to give numbers and titles a friendly, geometric presence, paired with **Plus Jakarta Sans** for all body copy, navigation, and UI labels. **Geist Mono** is reserved for account numbers or compact numeric codes. All currency values (`Rp 4.850.000`), percentages, and dates use `tabular-nums` so columns and totals align cleanly.

```yaml
typography:
  display-lg:
    fontFamily: "Rubik"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 44px
    letterSpacing: -0.75px
  display-lg-mobile:
    fontFamily: "Rubik"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -0.5px
  headline-lg:
    fontFamily: "Rubik"
    fontSize: 28px
    fontWeight: 600
    lineHeight: 36px
    letterSpacing: -0.4px
  headline-lg-mobile:
    fontFamily: "Rubik"
    fontSize: 22px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Rubik"
    fontSize: 22px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: -0.2px
  headline-sm:
    fontFamily: "Rubik"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: -0.1px
  title-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  title-md:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  title-sm:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.2px
  label-sm:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 11px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.3px
  mono-md:
    fontFamily: "Geist Mono"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0px
```

## Layout & Spacing

DOMAS uses a responsive **Bento Grid** layout on desktop (`max-w-6xl`, 12-column grid with `20px` gutters) that collapses smoothly to a single-column mobile stack (`16px` page padding) with a fixed bottom navigation bar on mobile and a clean top navigation bar on desktop. Spacing follows a strict `4px` base grid.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 20px
  gutter-2xl: 24px
  section: 32px
  page-margin: 24px
```

## Elevation & Depth

DOMAS avoids heavy drop shadows. Hierarchy is established through **tonal surface separation** (`#FFFFFF` cards on `#F8F9FA` canvas) and crisp `1px` low-contrast borders (`#E8EAED`). Interactive cards and buttons may use subtle hover border darkening (`#DADCE0`) or gentle background tinting rather than elevated shadows.

## Shapes

Cards and bento tiles use soft `16px` rounded corners (`rounded-lg`). Buttons, inputs, and action controls use `12px` rounded corners (`rounded-md`). Badges, filter chips, and progress bars use pill rounding (`rounded-full`).

```yaml
rounded:
  sm: 8px
  DEFAULT: 12px
  md: 12px
  lg: 16px
  xl: 20px
  full: 9999px
```

## Motion & Micro-interaction

Interactions are crisp and immediate. Hover and active state transitions complete in `120ms` using `ease-out`, while filter switches and modal/sheet entrances decelerate smoothly over `220ms`. Motion never animates layout geometryâ€”only `opacity`, `transform`, and color properties.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone of voice:** Clear, encouraging, and student-friendly Indonesian (`Total Saldo Sekarang`, `Pemasukan Bulan Ini`, `Pengeluaran Bulan Ini`, `3 Akun Aktif`). Never preachy or overly formal.
- **Capitalisation:** Sentence case for headings and labels; concise noun phrases for categories (`Makan`, `Kos`, `Transport`, `Hiburan`).
- **Button and action labels:** Action-oriented Indonesian phrases (`+ Tambah Akun`, `Transfer`, `+ Catat`).
- **Numbers, dates, and units:** Indonesian Rupiah formatted with period thousand separators and space after `Rp` (`Rp 4.850.000`, `+Rp 2.500.000`, `-Rp 45.000`). Dates use short Indonesian month names (`Des 2026`, `13 Des 2026`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** â†’ `@components/badge.html` â€” `badge-numeric`, `badge-dot`
- **Button** â†’ `@components/button.html` â€” `button-primary`, `button-icon`, `button-with-icon`
- **Card** â†’ `@components/card.html` â€” `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** â†’ `@components/chip.html` â€” `chip-action`, `chip-input`, `chip-with-icon`
- **Typography** â†’ `@components/typography.html` â€” `typography-display`, `typography-body`, `typography-label`

