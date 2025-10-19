import Foundation

// NOTE: The former `AnalyticsExport` JSON-export model lived here but was never
// instantiated anywhere in the app — the only real export path is CSV. It was
// removed as dead code. This file now hosts the shared CSV helper used by both
// export paths (SessionManager.exportToCSV and ImportExportView.generateCSVContent).

enum CSV {
    /// Escape a single CSV field per RFC 4180: wrap in double quotes and double any
    /// interior quotes whenever the value contains a comma, quote, or newline.
    /// Always quoting is also valid and simpler for downstream parsers, so we do that.
    static func escape(_ field: String) -> String {
        let escaped = field.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    /// Join already-computed fields into one escaped CSV row (no trailing newline).
    static func row(_ fields: [String]) -> String {
        fields.map { escape($0) }.joined(separator: ",")
    }
}
