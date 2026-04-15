# PRD: Claude Skills Menu Bar App

## Overview

A native macOS menu bar app that surfaces all Claude Code skills and commands at a glance. Designed for developers who work with Claude Code daily and need quick access to skill triggers and documentation without switching context.

---

## Problem Statement

Claude Code skills and commands are stored as markdown files across two directories (`~/.claude/skills/` and `~/.claude/commands/`). Users forget which skills exist and what triggers them, causing underutilization of configured skills. There is no discoverable interface outside of the Claude Code CLI.

---

## Goals

- Surface all available skills in a persistent, always-visible menu bar interface
- Enable one-click copy of the slash command for any skill
- Provide Quick Look-style full preview of skill documentation, translated to Japanese
- Require zero friction — available instantly without opening any app

## Non-Goals

- Editing or creating skills from the app
- Executing skills directly (no Claude API integration in v1)
- Syncing skills across machines

---

## User Flow

1. User clicks the menu bar icon
2. A popover appears listing all skills, sorted by most recently modified first
3. User scans the list — each row shows skill name + first line of Purpose
4. User clicks a skill name → slash command is copied to clipboard (e.g. `/code-review`)
5. User clicks the expand chevron → inline summary expands (Purpose + Triggers)
6. User presses Space on a focused skill row → full Quick Look-style sheet opens with the full markdown rendered and translated to Japanese
7. User closes the sheet and returns to the popover

---

## Core Features

### F1: Menu Bar Icon
- Persistent icon in the macOS menu bar
- Icon: SF Symbol `􀍱` (`sparkles` / wand symbol)
- Click opens the skills popover

### F2: Skills List
- Sources: `~/.claude/skills/` and `~/.claude/commands/` — combined and deduplicated by filename
- Sort: most recently modified file first
- Each row displays:
  - Skill name (derived from filename, formatted as title case)
  - Source badge: `skill` or `command` (subtle, low contrast)
  - First line of `## Purpose` as subtitle
  - Expand chevron (▶)
- Clicking the skill **name** copies `/skill-name` to clipboard and shows a brief "Copied!" confirmation

### F3: Inline Expand
- Clicking the expand chevron reveals:
  - Full `## Purpose` section
  - `## Trigger` section (list of trigger phrases)
- Collapses on second click
- Only one skill expanded at a time

### F4: Quick Look Preview
- Pressing **Space** on a focused skill row opens a full-screen sheet
- Content: full markdown file rendered with syntax highlighting
- Translation: all English text auto-translated to Japanese using macOS Translation framework (on-device, no API key required)
- Translation replaces the original by default; `EN / JP` toggle in top-right to switch
- Translation result cached in memory for the session (no re-translate on reopen)
- Close with Space, Esc, or close button

### F5: Launch at Login
- App registers as a Login Item via `SMAppService`
- Enabled by default on first launch
- Toggle available via right-click on the menu bar icon

### F6: File Watching
- Watches `~/.claude/skills/` and `~/.claude/commands/` via `DispatchSource.makeFileSystemObjectSource`
- List auto-refreshes within 1 second of any file add, remove, or modify

---

## UI Requirements

### Visual Style
- **Mode**: Dark only
- **Background**: `#1A1A1A` (popover), `#141414` (row hover)
- **Accent color**: `#E8651A` (Claude orange) for interactive elements, copy confirmation, badges
- **Typography**: SF Pro, system default sizes
- **Corner radius**: 10px for popover, 6px for rows
- **Popover width**: 360px fixed
- **Popover max height**: 480px with scroll

### Skill Row
```
▶  /code-review                          [skill]
   Perform comprehensive code review...
```
- Skill name: white, 14px medium
- Subtitle: gray `#888888`, 12px regular
- Badge: `#E8651A` at 40% opacity, 10px font
- Chevron: gray, animates 90° rotation when expanded

### Expanded Row
```
▼  /code-review                          [skill]
   Perform comprehensive code review...

   Purpose
   コードレビューをファイル、diff、PR全体に対して実行します。

   Triggers
   • "レビューして"
   • "チェックして"
   • "バグがないか調べて"
```

### Quick Look Sheet
- Full-screen sheet with `.ultraThinMaterial` blur background
- Markdown rendered with code blocks, headers, tables
- `EN / JP` toggle top-right; default: JP
- Spinner shown while translation is in progress

### Copy Confirmation
- Skill name briefly changes to `"Copied!"` in `#E8651A` for 1.5 seconds, then reverts

---

## Technical Considerations

### Stack
- **Language**: Swift
- **UI Framework**: SwiftUI
- **Target**: macOS 26+
- **Distribution**: Local build only (Xcode, no App Store)

### Key APIs
- `MenuBarExtra` — menu bar icon and popover
- `SMAppService` — Login Item registration
- `Translation` framework — on-device Japanese translation (no API key, no network)
- `DispatchSource.makeFileSystemObjectSource` — file watching
- `NSPasteboard` — clipboard copy

### Skill Parsing
- Read frontmatter if present (YAML between `---`)
- Extract `## Purpose` section: first paragraph after the heading
- Extract `## Trigger` section: bullet list items
- Derive slash command from filename: `code-review.md` → `/code-review`
- Sort by `modificationDate` from `FileManager`

### Translation
- Use `Translation` framework for on-device translation (English → Japanese)
- Translate full markdown text when Quick Look sheet opens
- Cache translated string in-memory keyed by file path + modification date
- No fallback needed (macOS 26 guaranteed)

---

## Out of Scope (v1)

- Editing or creating skills from the app
- Executing skills / sending to Claude
- Search / filter
- Light mode
- Global keyboard shortcut
- iOS / iPadOS
- iCloud sync

---

## Success Metrics

- Popover opens in under 100ms after clicking the menu bar icon
- Correct slash command copied on first click, every time
- Skills list reflects filesystem changes within 1 second
- Japanese translation appears within 2 seconds of opening Quick Look
