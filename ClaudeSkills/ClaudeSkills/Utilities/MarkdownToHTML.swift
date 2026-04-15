import Foundation

enum MarkdownToHTML {
    static func convert(_ markdown: String) -> String {
        let body = processMarkdown(markdown)
        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            background: #0d0d0d;
            color: #e0e0e0;
            font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif;
            font-size: 14px;
            line-height: 1.7;
            padding: 20px 24px 40px;
            max-width: 100%;
            word-wrap: break-word;
        }
        h1, h2, h3 {
            color: #E8651A;
            font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "Helvetica Neue", sans-serif;
            font-weight: 600;
            margin-top: 1.4em;
            margin-bottom: 0.5em;
            line-height: 1.3;
        }
        h1 { font-size: 20px; border-bottom: 1px solid #2a2a2a; padding-bottom: 6px; }
        h2 { font-size: 17px; }
        h3 { font-size: 15px; color: #d4793a; }
        h4, h5, h6 { color: #c8c8c8; font-weight: 600; margin-top: 1em; margin-bottom: 0.4em; font-size: 14px; }
        p { margin-bottom: 0.9em; }
        a { color: #E8651A; text-decoration: none; }
        a:hover { text-decoration: underline; }
        ul, ol {
            margin: 0.5em 0 0.9em 1.4em;
            padding: 0;
        }
        li { margin-bottom: 0.3em; }
        li > ul, li > ol { margin-top: 0.3em; margin-bottom: 0; }
        code {
            background: #1e1e1e;
            color: #e8a87c;
            font-family: "SF Mono", "Menlo", "Monaco", "Courier New", monospace;
            font-size: 12.5px;
            padding: 1px 5px;
            border-radius: 3px;
            border: 1px solid #2e2e2e;
        }
        pre {
            background: #1a1a1a;
            border: 1px solid #2e2e2e;
            border-radius: 6px;
            padding: 14px 16px;
            overflow-x: auto;
            margin: 0.7em 0 1em;
            font-size: 12.5px;
            line-height: 1.6;
        }
        pre code {
            background: none;
            border: none;
            padding: 0;
            color: #d4d4d4;
            font-size: inherit;
            border-radius: 0;
        }
        blockquote {
            border-left: 3px solid #E8651A;
            margin: 0.8em 0;
            padding: 0.4em 0 0.4em 1em;
            color: #aaa;
            font-style: italic;
        }
        table {
            border-collapse: collapse;
            width: 100%;
            margin: 0.8em 0 1em;
            font-size: 13px;
        }
        th, td {
            border: 1px solid #2e2e2e;
            padding: 7px 12px;
            text-align: left;
        }
        th {
            background: #1e1e1e;
            color: #E8651A;
            font-weight: 600;
        }
        tr:nth-child(even) td { background: #131313; }
        hr {
            border: none;
            border-top: 1px solid #2e2e2e;
            margin: 1.4em 0;
        }
        strong { color: #f0f0f0; font-weight: 600; }
        em { color: #c8c8c8; font-style: italic; }
        .task-item { list-style: none; margin-left: -1.4em; padding-left: 0; }
        .task-item input[type=checkbox] { margin-right: 6px; }
        </style>
        </head>
        <body>
        \(body)
        </body>
        </html>
        """
    }

    // MARK: - Core processor

    private static func processMarkdown(_ text: String) -> String {
        // Split into blocks (paragraphs, fenced code blocks, etc.)
        var result = ""
        let lines = text.components(separatedBy: "\n")
        var i = 0

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Fenced code block
            if trimmed.hasPrefix("```") {
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                i += 1
                var codeLines: [String] = []
                while i < lines.count && !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    codeLines.append(lines[i])
                    i += 1
                }
                i += 1 // consume closing ```
                let escaped = escapeHTML(codeLines.joined(separator: "\n"))
                let langAttr = lang.isEmpty ? "" : " class=\"language-\(lang)\""
                result += "<pre><code\(langAttr)>\(escaped)</code></pre>\n"
                continue
            }

            // Headings
            if let (level, text) = parseHeading(trimmed) {
                result += "<h\(level)>\(inlineMarkdown(text))</h\(level)>\n"
                i += 1
                continue
            }

            // Horizontal rule
            if trimmed == "---" || trimmed == "***" || trimmed == "___" ||
               trimmed == "- - -" || trimmed == "* * *" {
                result += "<hr>\n"
                i += 1
                continue
            }

            // Blockquote
            if trimmed.hasPrefix("> ") {
                var quoteLines: [String] = []
                while i < lines.count && lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("> ") {
                    let ql = lines[i].trimmingCharacters(in: .whitespaces)
                    quoteLines.append(String(ql.dropFirst(2)))
                    i += 1
                }
                let inner = processMarkdown(quoteLines.joined(separator: "\n"))
                result += "<blockquote>\(inner)</blockquote>\n"
                continue
            }

            // Ordered list
            if let _ = trimmed.range(of: #"^\d+\.\s"#, options: .regularExpression) {
                var listLines: [String] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if let _ = t.range(of: #"^\d+\.\s"#, options: .regularExpression) {
                        if let range = t.range(of: #"^\d+\.\s"#, options: .regularExpression) {
                            listLines.append(String(t[range.upperBound...]))
                        }
                        i += 1
                    } else { break }
                }
                result += "<ol>\n"
                for item in listLines {
                    result += "<li>\(inlineMarkdown(item))</li>\n"
                }
                result += "</ol>\n"
                continue
            }

            // Unordered list
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") || trimmed.hasPrefix("• ") {
                var listLines: [String] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if t.hasPrefix("- ") || t.hasPrefix("* ") || t.hasPrefix("+ ") || t.hasPrefix("• ") {
                        // Task list item
                        var item = t
                        for prefix in ["- ", "* ", "+ ", "• "] {
                            if item.hasPrefix(prefix) { item = String(item.dropFirst(prefix.count)); break }
                        }
                        listLines.append(item)
                        i += 1
                    } else { break }
                }
                result += "<ul>\n"
                for item in listLines {
                    if item.hasPrefix("[ ] ") {
                        result += "<li class=\"task-item\"><input type=\"checkbox\" disabled> \(inlineMarkdown(String(item.dropFirst(4))))</li>\n"
                    } else if item.hasPrefix("[x] ") || item.hasPrefix("[X] ") {
                        result += "<li class=\"task-item\"><input type=\"checkbox\" checked disabled> \(inlineMarkdown(String(item.dropFirst(4))))</li>\n"
                    } else {
                        result += "<li>\(inlineMarkdown(item))</li>\n"
                    }
                }
                result += "</ul>\n"
                continue
            }

            // Table
            if trimmed.contains("|") && trimmed.hasPrefix("|") {
                var tableLines: [String] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if t.contains("|") { tableLines.append(t); i += 1 }
                    else { break }
                }
                result += renderTable(tableLines)
                continue
            }

            // Blank line
            if trimmed.isEmpty {
                i += 1
                continue
            }

            // Regular paragraph — collect consecutive non-blank, non-special lines
            var paraLines: [String] = []
            while i < lines.count {
                let t = lines[i].trimmingCharacters(in: .whitespaces)
                if t.isEmpty { break }
                if t.hasPrefix("#") || t.hasPrefix("```") || t.hasPrefix("> ") ||
                   t.hasPrefix("- ") || t.hasPrefix("* ") || t.hasPrefix("+ ") ||
                   t.hasPrefix("• ") || t == "---" || t == "***" { break }
                if let _ = t.range(of: #"^\d+\.\s"#, options: .regularExpression) { break }
                paraLines.append(lines[i])
                i += 1
            }
            if !paraLines.isEmpty {
                let text = paraLines.joined(separator: " ")
                result += "<p>\(inlineMarkdown(text))</p>\n"
            }
        }

        return result
    }

    // MARK: - Helpers

    private static func parseHeading(_ line: String) -> (Int, String)? {
        var level = 0
        for ch in line {
            if ch == "#" { level += 1 } else { break }
        }
        guard level > 0 && level <= 6 else { return nil }
        let rest = String(line.dropFirst(level)).trimmingCharacters(in: .whitespaces)
        guard !rest.isEmpty else { return nil }
        return (level, rest)
    }

    private static func renderTable(_ lines: [String]) -> String {
        guard lines.count >= 1 else { return "" }
        func cells(_ line: String) -> [String] {
            var parts = line.components(separatedBy: "|")
            // Remove empty first/last if line starts/ends with |
            if parts.first?.trimmingCharacters(in: .whitespaces).isEmpty == true { parts.removeFirst() }
            if parts.last?.trimmingCharacters(in: .whitespaces).isEmpty == true { parts.removeLast() }
            return parts.map { $0.trimmingCharacters(in: .whitespaces) }
        }

        let headers = cells(lines[0])
        var html = "<table>\n<thead><tr>\n"
        for h in headers { html += "<th>\(inlineMarkdown(h))</th>\n" }
        html += "</tr></thead>\n<tbody>\n"

        // Skip separator line (index 1 if it contains ---)
        let dataStart = lines.count > 1 && lines[1].contains("---") ? 2 : 1
        for row in lines[dataStart...] {
            let rowCells = cells(row)
            html += "<tr>\n"
            for cell in rowCells { html += "<td>\(inlineMarkdown(cell))</td>\n" }
            html += "</tr>\n"
        }

        html += "</tbody></table>\n"
        return html
    }

    /// Process inline markdown: bold, italic, code, links
    private static func inlineMarkdown(_ text: String) -> String {
        var s = escapeHTML(text)

        // Inline code (must come before bold/italic to avoid double-processing)
        s = replacePattern(s, pattern: "`([^`]+)`", template: "<code>$1</code>")

        // Bold+italic ***text***
        s = replacePattern(s, pattern: #"\*\*\*(.+?)\*\*\*"#, template: "<strong><em>$1</em></strong>")
        // Bold **text**
        s = replacePattern(s, pattern: #"\*\*(.+?)\*\*"#, template: "<strong>$1</strong>")
        // Italic *text*
        s = replacePattern(s, pattern: #"\*(.+?)\*"#, template: "<em>$1</em>")
        // Bold __text__
        s = replacePattern(s, pattern: #"__(.+?)__"#, template: "<strong>$1</strong>")
        // Italic _text_
        s = replacePattern(s, pattern: #"_(.+?)_"#, template: "<em>$1</em>")
        // Strikethrough ~~text~~
        s = replacePattern(s, pattern: #"~~(.+?)~~"#, template: "<del>$1</del>")
        // Links [text](url)
        s = replacePattern(s, pattern: #"\[([^\]]+)\]\(([^)]+)\)"#, template: "<a href=\"$2\">$1</a>")

        return s
    }

    private static func escapeHTML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
         .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func replacePattern(_ input: String, pattern: String, template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return input }
        let range = NSRange(input.startIndex..., in: input)
        return regex.stringByReplacingMatches(in: input, range: range, withTemplate: template)
    }
}
