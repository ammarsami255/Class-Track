---
name: "ClassTrack — NCTU Design System"
description: "Modern dark-mode academic UI system for ClassTrack, inspired by New Cairo Technological University (NCTU) with Material 3 structure and subtle technical precision."
---

## Overview

ClassTrack is a practical, everyday mobile attendance and quiz application for students and faculty at New Cairo Technological University (NCTU). The visual language pairs a deep navy-slate dark-mode canvas with disciplined amber-gold primary actions and cobalt-blue secondary controls.

Built on Material 3 principles and an 8px spatial grid, the interface prioritizes clarity, legibility, and calm operational confidence over decorative flair. Technical character comes from crisp typographic hierarchy, tabular numerals for timers and academic IDs, and restrained geometric branding—never from neon glows, circuit patterns, or HUD clutter.

## Colors

The palette is anchored in deep navy surfaces (`#060D24` background, `#0D1942` surface, `#111F46` elevated surface) with crisp white primary text and cool slate secondary text. Gold (`#F59E0B`) is reserved strictly for primary actions and active selection states; Blue (`#2563EB`) supports secondary interactive controls; Green (`#10B981`), Red (`#EF4444`), and Sky (`#38BDF8`) communicate verified, rejected/error, and informational system states.

- **Background & Surfaces:** Three tonal navy tiers separate the canvas, standard cards/sheets, and elevated modals or sticky headers without relying on heavy drop shadows or gradients.
- **Accents:** Never use multiple accent colors simultaneously on a single card or row.
- **Borders:** Subtle `#24345D` outlines are used sparingly—only where tonal contrast alone does not sufficiently separate interactive controls or list dividers.

```yaml
colors:
  background: "#060D24"
  on-background: "#FFFFFF"
  surface: "#0D1942"
  on-surface: "#FFFFFF"
  surface-elevated: "#111F46"
  on-surface-elevated: "#FFFFFF"
  on-surface-variant: "#94A3B8"
  primary: "#F59E0B"
  on-primary: "#060D24"
  primary-container: "#2B2111"
  on-primary-container: "#F59E0B"
  secondary: "#2563EB"
  on-secondary: "#FFFFFF"
  secondary-container: "#13265A"
  on-secondary-container: "#93C5FD"
  success: "#10B981"
  on-success: "#060D24"
  success-container: "#0B292F"
  on-success-container: "#34D399"
  error: "#EF4444"
  on-error: "#060D24"
  error-container: "#2E1528"
  on-error-container: "#FCA5A5"
  info: "#38BDF8"
  on-info: "#060D24"
  info-container: "#0E2949"
  on-info-container: "#7DD3FC"
  outline: "#24345D"
  outline-variant: "#18254A"
```

## Typography

**Inter** is the sole typeface across the application, providing clean geometric legibility on 390px mobile screens. Timers, student/staff IDs, GPS distances, and quiz scores use tabular numerals (`font-feature-settings: "tnum" 1`) so live countdowns and aligned data columns never jitter. Uppercase styling is restricted to compact status tags (`label-sm`).

```yaml
typography:
  timer-lg:
    fontFamily: "Inter"
    fontSize: 32px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -0.5px
    fontFeature: "\"tnum\" 1"
  headline-lg:
    fontFamily: "Inter"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 32px
    letterSpacing: -0.3px
  headline-md:
    fontFamily: "Inter"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: -0.2px
  title-lg:
    fontFamily: "Inter"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Inter"
    fontSize: 13px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.2px
  label-sm:
    fontFamily: "Inter"
    fontSize: 11px
    fontWeight: 600
    lineHeight: 14px
    letterSpacing: 0.4px
```

## Layout & Spacing

All screens are designed for a **390 × 844** mobile viewport using a fluid single-column layout anchored on an **8px** grid (with a 4px micro-step for tight icon-text gaps). Standard horizontal screen margins are 16px (`page-x`), vertical section spacing is 24px (`lg`), and bottom navigation / sticky action bars respect mobile safe areas. Not every element belongs in a card: simple lists use clean `1px` `#18254A` dividers and generous padding rather than nested boxes.

```yaml
spacing:
  xs: 4px
  sm: 8px
  md: 16px
  lg: 24px
  xl: 32px
  2xl: 48px
  page-x: 16px
  page-y: 16px
```

## Elevation & Depth

Hierarchy relies on **tonal surface stepping** (`background` → `surface` → `surface-elevated`) rather than drop shadows, blur, or glowing borders. Bottom sheets, dialogs, and sticky session headers use `surface-elevated` (`#111F46`) with a crisp `1px` `outline` (`#24345D`) top or outer border to separate cleanly from scrolling content underneath. No glassmorphism (`backdrop-blur`), neon glows, or colored shadows are permitted.

## Shapes

Moderate, disciplined corner radii between 10px and 16px keep controls approachable and structured. Primary buttons and inputs use `12px` (`md`); class cards, modals, and bottom sheets use `16px` (`lg`); compact status tags use `8px` (`sm`) or pill (`full`) only for compact status indicators.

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

Motion is functional and restrained. State transitions on buttons, tabs, and answer options resolve quickly (`120ms`). Bottom sheets and modal dialogs enter with a smooth deceleration curve (`220ms`) and exit slightly faster (`150ms`). Continuous decorative animations, pulsing dots, and ambient loops are prohibited; only active 120-second session countdowns and explicit confirmation transitions animate.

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

Copy is direct, academic, and calm.
- **Tone:** Practical, clear, and respectful—never playful, promotional, or alarmist.
- **Capitalisation:** Sentence case for headings, body text, and form labels. Short uppercase (`PRESENT`, `SESSION ACTIVE`, `MODE 2`) is used strictly for compact status indicators and primary attendance state labels.
- **Terminology:** Use consistent domain terms: *Class* (not Course/Room interchangeably in UI labels), *Join Code*, *Attendance Session*, *Punch In*, *Quiz*, *Present*, *Rejected*, *Absent*.
- **Numbers:** Always use tabular numerals for countdowns (`01:38`), IDs (`20231408`), distances (`18m`), and scores (`4 / 5`).
- **Errors:** Calm, informative, and actionable—explain what blocked the action and provide a single clear next step.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Modal** → `@components/modal.html` — `modal-standard`, `modal-alert`, `modal-drawer`
- **Tabs** → `@components/tabs.html` — `tabs-horizontal`, `tabs-with-icon`
