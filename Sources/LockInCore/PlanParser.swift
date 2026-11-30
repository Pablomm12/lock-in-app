import Foundation

/// Imports the small Markdown subset used by a study plan, without reading or writing files.
public enum PlanParser {
    public static func parse(_ markdown: String) -> StudyPlan {
        var title = "Study Plan"
        var hasTitle = false
        var week: Int?
        var fence: (marker: Character, length: Int)?
        var tasks: [PlanTask] = []
        var occurrences: [String: Int] = [:]

        let lines = markdown.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n")
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let activeFence = fence {
                if let marker = fenceMarker(in: trimmed), marker.marker == activeFence.marker,
                   marker.length >= activeFence.length, marker.remainder.isEmpty {
                    fence = nil
                }
                continue
            }
            if let marker = fenceMarker(in: trimmed),
               marker.marker != "`" || !marker.remainder.contains("`") {
                fence = (marker.marker, marker.length)
                continue
            }

            if let heading = captures(headingPattern, in: trimmed) {
                let level = heading[0].count
                let text = heading[1].replacingOccurrences(of: #"\s+#+\s*$"#, with: "", options: .regularExpression)
                if level == 1, !hasTitle {
                    let candidate = normalize(renderWikiLinks(text))
                    if !candidate.isEmpty { title = candidate; hasTitle = true }
                }
                if level <= 3 { week = nil }
                if level == 3, let match = captures(weekPattern, in: text),
                   let number = Int(match[0]), number > 0 {
                    week = number
                }
                continue
            }

            guard let week, let checkbox = captures(checkboxPattern, in: line) else { continue }
            let body = checkbox[1]
            let bodyNSString = body as NSString
            let protected = protectedPattern.matches(in: body, range: NSRange(location: 0, length: bodyNSString.length))
            let tags = tagPattern.matches(in: body, range: NSRange(location: 0, length: bodyNSString.length))
                .filter { tag in !protected.contains { NSIntersectionRange($0.range, tag.range).length > 0 } }
            let names = tags.map { bodyNSString.substring(with: $0.range(at: 1)).lowercased() }
            // The side project is outside the five primary tracks, even on a mixed-tag line.
            guard !names.contains("lockin"), let track = names.lazy.compactMap(track(for:)).first else { continue }

            let taskTitle = NSMutableString(string: body)
            for tag in tags.reversed() { taskTitle.deleteCharacters(in: tag.range) }
            let cleanedTitle = normalize(renderWikiLinks(taskTitle as String))
            guard !cleanedTitle.isEmpty else { continue }

            // An injective, versioned encoding avoids randomized hashes and hash collisions.
            let encodedTitle = Data(cleanedTitle.utf8).base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
            let identity = "task-v1-\(week)-\(track.rawValue)-\(encodedTitle)"
            let occurrence = occurrences[identity, default: 0] + 1
            occurrences[identity] = occurrence
            tasks.append(PlanTask(
                id: "\(identity)-\(occurrence)", title: cleanedTitle, track: track,
                week: week, sourceCompleted: checkbox[0].lowercased() == "x"
            ))
        }
        return StudyPlan(title: title, tasks: tasks)
    }

    private static let headingPattern = regex(#"^(#{1,6})[ \t]+(.+)$"#)
    private static let weekPattern = regex(#"(?i)^W([0-9]+)(?=$|[\s:—–·.()\-])"#)
    private static let checkboxPattern = regex(#"^[ \t]*[-*+][ \t]+\[([ xX])\][ \t]+(.+)$"#)
    private static let tagPattern = regex(#"(?<!\S)#([A-Za-z][A-Za-z0-9_-]*)\b"#)
    private static let protectedPattern = regex(#"(`+).*?\1|\[\[[^\]]+\]\]"#)
    private static let wikiPattern = regex(#"\[\[([^\]]+)\]\]"#)

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // All patterns are private constants, checked by the parser test suite.
        try! NSRegularExpression(pattern: pattern)
    }

    private static func captures(_ regex: NSRegularExpression, in string: String) -> [String]? {
        let nsString = string as NSString
        guard let match = regex.firstMatch(in: string, range: NSRange(location: 0, length: nsString.length)) else { return nil }
        return (1..<match.numberOfRanges).map { nsString.substring(with: match.range(at: $0)) }
    }

    private static func normalize(_ string: String) -> String {
        string.precomposedStringWithCanonicalMapping.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func renderWikiLinks(_ string: String) -> String {
        let result = NSMutableString(string: string)
        let nsString = string as NSString
        for match in wikiPattern.matches(in: string, range: NSRange(location: 0, length: nsString.length)).reversed() {
            let content = nsString.substring(with: match.range(at: 1))
            let parts = content.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
            let display = parts.count == 2 && !parts[1].isEmpty ? parts[1] : parts[0]
            result.replaceCharacters(in: match.range, with: String(display))
        }
        return result as String
    }

    private static func track(for tag: String) -> Track? {
        switch tag {
        case "agentic": .agentic
        case "security": .security
        case "sysdesign": .sysdesign
        case "go", "opensource", "oss", "git": .go
        case "career", "portfolio", "job", "freelance": .career
        default: nil
        }
    }

    private static func fenceMarker(in line: String) -> (marker: Character, length: Int, remainder: String)? {
        guard let first = line.first, first == "`" || first == "~" else { return nil }
        let count = line.prefix(while: { $0 == first }).count
        guard count >= 3 else { return nil }
        return (first, count, line.dropFirst(count).trimmingCharacters(in: .whitespaces))
    }
}
