import SwiftUI

/// Markdown in Coach-Antworten: Überschriften, Listen, Codeblöcke und Absätze; Fett, Kursiv, Code und Links im Text.
/// Funktioniert auch mit halben Antworten, weil der Parser nie auf ein Ende wartet.
enum CoachMarkdown {
    enum Block: Equatable {
        case paragraph(String)
        case heading(String)
        case bullet(String)
        case numbered(String, String)
        case code(String)
    }

    static func blocks(_ text: String) -> [Block] {
        var blocks: [Block] = []
        var paragraph: [String] = []
        var code: [String]?

        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: "\n"))) }
            paragraph = []
        }

        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if let open = code { blocks.append(.code(open.joined(separator: "\n"))); code = nil } else { flush(); code = [] }
            } else if code != nil {
                code?.append(line)
            } else if trimmed.isEmpty {
                flush()
            } else if let heading = trimmed.firstMatch(of: /^#{1,6}\s+(.+)$/) {
                flush(); blocks.append(.heading(String(heading.1)))
            } else if let bullet = trimmed.firstMatch(of: /^[-*•]\s+(.+)$/) {
                flush(); blocks.append(.bullet(String(bullet.1)))
            } else if let item = trimmed.firstMatch(of: /^(\d+)[.)]\s+(.+)$/) {
                flush(); blocks.append(.numbered(String(item.1), String(item.2)))
            } else {
                paragraph.append(trimmed)
            }
        }
        if let open = code { blocks.append(.code(open.joined(separator: "\n"))) }
        flush()
        return blocks
    }

    static func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }
}

struct CoachMarkdownText: View {
    let text: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            ForEach(Array(CoachMarkdown.blocks(text).enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
        .foregroundStyle(color)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func view(for block: CoachMarkdown.Block) -> some View {
        switch block {
        case .paragraph(let text):
            Text(CoachMarkdown.inline(text)).font(.formaBody)
        case .heading(let text):
            Text(CoachMarkdown.inline(text)).font(.system(.headline, weight: .semibold))
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                Text("•").font(.formaBody)
                Text(CoachMarkdown.inline(text)).font(.formaBody)
            }
        case .numbered(let number, let text):
            HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                Text("\(number).").font(.formaBody.monospacedDigit())
                Text(CoachMarkdown.inline(text)).font(.formaBody)
            }
        case .code(let code):
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code).font(.system(.footnote, design: .monospaced)).padding(Space.s3)
            }
            .background(RoundedRectangle(cornerRadius: Radius.plate / 2, style: .continuous).fill(Theme.background))
        }
    }
}
