import Foundation
import SwiftUI

struct Session: Identifiable, Codable {
    var id = UUID()
    var date: Date
    var timestamp: Date
    var description: String
    var categories: [String: CategoryData]
    var totalCount: Int
    var duration: Int = 15 // Duration in minutes, default is 15
    
    enum CodingKeys: String, CodingKey {
        case id, date, timestamp, description, categories, totalCount, duration
    }
    
    init(id: UUID = UUID(), date: Date, timestamp: Date, description: String, categories: [String: CategoryData], totalCount: Int, duration: Int = 15) {
        self.id = id
        self.date = date
        self.timestamp = timestamp
        self.description = description
        self.categories = categories
        self.totalCount = totalCount
        self.duration = duration
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Decode every field defensively so a single missing/renamed key in older
        // or partially-written data can't fail the whole [Session] decode and
        // trigger a silent history wipe. Only `id` is truly required; everything
        // else falls back to a sane default.
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        let decodedTimestamp = try container.decodeIfPresent(Date.self, forKey: .timestamp)
        let decodedDate = try container.decodeIfPresent(Date.self, forKey: .date)
        timestamp = decodedTimestamp ?? decodedDate ?? Date()
        date = decodedDate ?? timestamp
        description = try container.decodeIfPresent(String.self, forKey: .description) ?? ""
        categories = try container.decodeIfPresent([String: CategoryData].self, forKey: .categories) ?? [:]
        totalCount = try container.decodeIfPresent(Int.self, forKey: .totalCount) ?? 0
        // Default to 15 if duration is not present (for backward compatibility)
        duration = try container.decodeIfPresent(Int.self, forKey: .duration) ?? 15
    }
    
    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        return formatter.string(from: date)
    }
    
    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: timestamp)
    }
}

extension CategoryData {
    /// Best available display name for this category: the name captured at logging
    /// time, falling back to a caller-resolved name (e.g. a live lookup), then the
    /// raw key. Keeps analytics/export readable even after a task is renamed/deleted.
    func displayName(fallback resolved: String? = nil, key: String) -> String {
        if let categoryName, !categoryName.isEmpty { return categoryName }
        if let resolved, !resolved.isEmpty { return resolved }
        return key
    }
}

struct CategoryData: Codable {
    let color: String
    let count: Int
    // Human-readable name captured at logging time so sessions are self-describing.
    // Category keys are UUIDs/ids that may be renamed or deleted later, so storing
    // the name here keeps analytics and CSV export correct after the fact.
    // Optional for backward compatibility with sessions saved before this field existed.
    var categoryName: String?

    enum CodingKeys: String, CodingKey {
        case color, count, categoryName
    }

    init(color: String, count: Int, categoryName: String? = nil) {
        self.color = color
        self.count = count
        self.categoryName = categoryName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        color = try container.decodeIfPresent(String.self, forKey: .color) ?? "#3b82f6"
        count = try container.decodeIfPresent(Int.self, forKey: .count) ?? 0
        categoryName = try container.decodeIfPresent(String.self, forKey: .categoryName)
    }
}

struct Category: Identifiable, Codable {
    let id: String
    var name: String
    var color: Color
    
    enum CodingKeys: String, CodingKey {
        case id, name, color
    }
    
    init(id: String, name: String, color: Color) {
        self.id = id
        self.name = name
        self.color = color
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        let colorHex = try container.decode(String.self, forKey: .color)
        color = Color(hex: colorHex) ?? .blue
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(color.toHex(), forKey: .color)
    }
}

extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")
        
        var rgb: UInt64 = 0
        
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else { return nil }
        
        self.init(
            red: Double((rgb & 0xFF0000) >> 16) / 255.0,
            green: Double((rgb & 0x00FF00) >> 8) / 255.0,
            blue: Double(rgb & 0x0000FF) / 255.0
        )
    }
    
    func toHex() -> String {
        let uiColor = PlatformColor(self)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        
        uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        
        let rgb: Int = (Int)(red * 255) << 16 | (Int)(green * 255) << 8 | (Int)(blue * 255) << 0
        
        return String(format: "#%06x", rgb)
    }
    
    var components: (red: Double, green: Double, blue: Double, alpha: Double) {
        let uiColor = PlatformColor(self)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        
        uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        
        return (Double(red), Double(green), Double(blue), Double(alpha))
    }
}
