# ClaudeSkills (macOS menu bar app)

macOS SwiftUI app that lists skills from `~/.claude/skills/` and `~/.claude/commands/`, shown in a `MenuBarExtra` window with an inline Quick Preview (`NSPanel`) featuring EN↔JP translation.

## Architecture

```
ClaudeSkills/ClaudeSkills/
├── ClaudeSkillsApp.swift           # @main, MenuBarExtra(.window), Settings
├── Models/Skill.swift              # Skill struct + SkillSource enum
├── Managers/
│   ├── SkillsManager.swift         # DispatchSource file-watcher on ~/.claude/skills|commands
│   ├── TranslationManager.swift    # On-disk cache for Apple Translation results
│   └── QuickLookPanelController.swift  # Owns the NSPanel for Quick Preview
├── Views/
│   ├── SkillListView.swift         # Menu bar list + key monitor (arrows / space / Esc)
│   ├── SkillRowView.swift          # One row with hover + copy button
│   └── QuickLookView.swift         # Preview content (WKWebView + Translation)
├── Utilities/
│   ├── Color+Hex.swift
│   └── MarkdownToHTML.swift        # Inline CSS string rendered into the WKWebView
├── Resources/Info.plist
└── ClaudeSkills.entitlements
```

Not using xcodegen — `project.pbxproj` is authoritative source. After adding a new `.swift` file, manually add it to the Xcode target.

## Build

```bash
xcodebuild -project ClaudeSkills.xcodeproj -scheme ClaudeSkills -configuration Debug build
```

## SourceKit diagnostics ≠ truth

After Edit, the in-editor diagnostics often report index-stale errors like `Cannot find type 'Skill' in scope` even when the type is defined in a sibling file and `xcodebuild` passes cleanly. **Trust `xcodebuild` output, not the diagnostics panel.** Do not re-Read unrelated files to confirm that a symbol exists.

## UI conventions

- Brand orange: `#E8651A` (hover/selected accents)
- Neutral dark scale: `#111111` / `#2a2a2a` / `#3a3a3a` / `#444444` / `#666666` / `#888888` / `#BBBBBB`
- Same hex values are duplicated across `Views/*.swift` and the inline CSS string in `Utilities/MarkdownToHTML.swift`. A `Theme.swift` + CSS-extraction cleanup is the right move when touching more than one color at once.
- **When tweaking any color: update BOTH the Swift call sites AND the CSS string in `MarkdownToHTML.swift`.** They will silently drift otherwise — the Quick Preview panel uses the CSS, the rest of the app uses Swift.

## .lgtm/tasks workflow

`.lgtm/tasks/<uuid>.md` tracks user requests. Each has YAML frontmatter (`status:`, `summary:`). The global `lgtm-task-sync` skill auto-writes the Japanese `summary:` line at the end of any turn that did Edit/Write or a mutating Bash — see `~/.claude/skills/lgtm-task-sync.md`.

## Repo

GitHub: `tomo-at/skill-preview` — branch `main`.
