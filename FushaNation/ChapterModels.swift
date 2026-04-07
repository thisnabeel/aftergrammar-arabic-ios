import Foundation
import UIKit

struct ChaptersTreeResponse: Decodable {
    let chapters: [ChapterNode]
}

struct ChapterNode: Decodable, Identifiable, Hashable {
    let id: Int
    let title: String
    let description: String?
    let chapterId: Int?
    let position: Int
    let languageId: Int
    /// `"Free"` or `"Premium"` from API; optional for older payloads.
    let tier: String?
    /// Omitted from TOC when `true`.
    let hidden: Bool
    let comingSoon: Bool
    let children: [ChapterNode]

    private enum CodingKeys: String, CodingKey {
        case id, title, description, chapterId, position, languageId, tier, hidden, comingSoon, children
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        chapterId = try c.decodeIfPresent(Int.self, forKey: .chapterId)
        position = try c.decode(Int.self, forKey: .position)
        languageId = try c.decode(Int.self, forKey: .languageId)
        tier = try c.decodeIfPresent(String.self, forKey: .tier)
        hidden = try c.decodeIfPresent(Bool.self, forKey: .hidden) ?? false
        comingSoon = try c.decodeIfPresent(Bool.self, forKey: .comingSoon) ?? false
        children = try c.decodeIfPresent([ChapterNode].self, forKey: .children) ?? []
    }

    var isPremiumTier: Bool {
        guard let t = tier?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !t.isEmpty else { return false }
        return t == "premium"
    }

    /// Sorted children that are not `hidden` (API may still nest hidden nodes).
    var visibleChildren: [ChapterNode] {
        children.filter { !$0.hidden }.sorted { $0.position < $1.position }
    }
}

struct ChapterDetailResponse: Decodable {
    let chapter: ChapterMetadata
    let chapterImages: [ChapterImageDTO]?
    let language: LanguageInfo
    let chapterLayers: [ChapterLayer]
    let itemsLayerId: Int?
    let itemsPage: Int?
    let itemsPerPage: Int?
    let viewerIsAdmin: Bool?
}

struct ChapterMetadata: Decodable {
    let id: Int
    let title: String
    let description: String?
    let chapterMode: String?
    let tier: String?
    let chapterId: Int?
    let position: Int
    let languageId: Int
    let hidden: Bool
    let comingSoon: Bool

    private enum CodingKeys: String, CodingKey {
        case id, title, description, chapterMode, tier, chapterId, position, languageId, hidden, comingSoon
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        chapterMode = try c.decodeIfPresent(String.self, forKey: .chapterMode)
        tier = try c.decodeIfPresent(String.self, forKey: .tier)
        chapterId = try c.decodeIfPresent(Int.self, forKey: .chapterId)
        position = try c.decode(Int.self, forKey: .position)
        languageId = try c.decode(Int.self, forKey: .languageId)
        hidden = try c.decodeIfPresent(Bool.self, forKey: .hidden) ?? false
        comingSoon = try c.decodeIfPresent(Bool.self, forKey: .comingSoon) ?? false
    }

    var isPremiumTier: Bool {
        guard let t = tier?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !t.isEmpty else { return false }
        return t == "premium"
    }
}

struct LanguageInfo: Decodable {
    let id: Int
    let direction: String?
}

struct ChapterLayer: Decodable, Identifiable {
    let id: Int
    let title: String
    let active: Bool
    let isDefault: Bool
    let position: Int
    let chapterLayerItemsCount: Int?
    let chapterLayerItemsHasMore: Bool?
    let chapterLayerItems: [ChapterLayerItem]
}

/// Optional reading variant for a layer item (e.g. harakaat, grammar).
struct ChapterSubLayerItem: Decodable, Identifiable, Hashable {
    let id: Int
    let languageChapterSublayerId: Int
    let sublayerName: String
    let body: String
    let hint: String?
}

/// Wizard output for a `LanguageChapterBlockableSet` on one layer item (`details` JSON).
struct ChapterLayerBlockDetailsPayload: Decodable, Hashable {
    let items: [ChapterBlockTileFields]
    let displayKeys: ChapterLayerBlockDisplayKeys?

    enum CodingKeys: String, CodingKey {
        case items
        case displayKeys = "display_keys"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decodeIfPresent([ChapterBlockTileFields].self, forKey: .items) ?? []
        displayKeys = try c.decodeIfPresent(ChapterLayerBlockDisplayKeys.self, forKey: .displayKeys)
    }
}

struct ChapterLayerBlockDisplayKeys: Decodable, Hashable {
    let primaryKey: String?
    let subtitleKey: String?

    enum CodingKeys: String, CodingKey {
        case primary
        case subtitle
        case secondary
        case main
        case sub
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        primaryKey = try c.decodeIfPresent(String.self, forKey: .primary)
            ?? c.decodeIfPresent(String.self, forKey: .main)
        subtitleKey = try c.decodeIfPresent(String.self, forKey: .subtitle)
            ?? c.decodeIfPresent(String.self, forKey: .secondary)
            ?? c.decodeIfPresent(String.self, forKey: .sub)
    }
}

/// One row in `details.items` — arbitrary string keys from the block set options.
struct ChapterBlockTileFields: Decodable, Hashable {
    private struct AnyCodingKey: CodingKey, Hashable {
        var stringValue: String
        init(_ s: String) { stringValue = s }
        init?(stringValue: String) { self.stringValue = stringValue }
        var intValue: Int? { nil }
        init?(intValue: Int) { nil }
    }

    let fields: [String: String]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: AnyCodingKey.self)
        var dict: [String: String] = [:]
        for key in container.allKeys {
            if let s = try? container.decode(String.self, forKey: key) {
                dict[key.stringValue] = s
            } else if let i = try? container.decode(Int.self, forKey: key) {
                dict[key.stringValue] = String(i)
            } else if let d = try? container.decode(Double.self, forKey: key) {
                dict[key.stringValue] = ChapterBlockTileFields.doubleString(d)
            } else if let b = try? container.decode(Bool.self, forKey: key) {
                dict[key.stringValue] = b ? "true" : "false"
            }
        }
        fields = dict
    }

    private static func doubleString(_ d: Double) -> String {
        if d.rounded() == d { return String(Int(d)) }
        return String(d)
    }

    func value(for key: String?) -> String? {
        guard let key, let v = fields[key] else { return nil }
        let t = v.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    /// First non-empty value when ordered by key (stable preview).
    var firstNonEmptySortedValue: String? {
        fields.sorted { $0.key < $1.key }.compactMap { pair -> String? in
            let t = pair.value.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }.first
    }
}

struct ChapterLayerBlock: Decodable, Identifiable, Hashable {
    let id: Int
    let chapterLayerItemId: Int?
    let details: ChapterLayerBlockDetailsPayload?

    enum CodingKeys: String, CodingKey {
        case id
        case chapterLayerItemId = "chapter_layer_item_id"
        case details
    }
}

/// One bottom-bar tile: one row in `ChapterLayerBlock.details.items`. Several tiles can share the same `blockId`.
struct ChapterLayerBlockTileSource: Hashable {
    let blockId: Int
    let chapterLayerItemId: Int?
    /// 0-based index in that block’s `details.items` array (not “visible-only” index).
    let rowIndexInBlock: Int
    let main: String
    let sub: String?
}

struct ChapterLayerItem: Decodable, Identifiable, Hashable {
    let id: Int
    let chapterLayerId: Int
    let body: String
    let style: String
    let hint: String?
    let position: Int
    let subLayerItems: [ChapterSubLayerItem]
    let chapterLayerBlocks: [ChapterLayerBlock]

    private enum CodingKeys: String, CodingKey {
        case id, chapterLayerId, body, style, hint, position, subLayerItems, chapterLayerBlocks
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        chapterLayerId = try c.decode(Int.self, forKey: .chapterLayerId)
        body = try c.decode(String.self, forKey: .body)
        style = try c.decode(String.self, forKey: .style)
        hint = try c.decodeIfPresent(String.self, forKey: .hint)
        position = try c.decode(Int.self, forKey: .position)
        subLayerItems = try c.decodeIfPresent([ChapterSubLayerItem].self, forKey: .subLayerItems) ?? []
        chapterLayerBlocks = try c.decodeIfPresent([ChapterLayerBlock].self, forKey: .chapterLayerBlocks) ?? []
    }

    /// Merge helper when building layers in memory (pagination).
    init(
        id: Int,
        chapterLayerId: Int,
        body: String,
        style: String,
        hint: String?,
        position: Int,
        subLayerItems: [ChapterSubLayerItem],
        chapterLayerBlocks: [ChapterLayerBlock] = []
    ) {
        self.id = id
        self.chapterLayerId = chapterLayerId
        self.body = body
        self.style = style
        self.hint = hint
        self.position = position
        self.subLayerItems = subLayerItems
        self.chapterLayerBlocks = chapterLayerBlocks
    }

    /// Normalizes wizard strings for compact one-line tile display.
    private static func normalizeBlockDisplayText(_ s: String) -> String {
        if s.isEmpty { return "" }

        var text = s.replacingOccurrences(of: "\t", with: " \\ ")
        text = text.replacingOccurrences(of: "<br\\s*/?>", with: " ", options: [.regularExpression, .caseInsensitive])
        text = text.replacingOccurrences(of: "<[^>]+>", with: " ", options: [.regularExpression])

        // Decode common HTML entities (&amp;, &#...;) when payload includes HTML-ish text.
        if (text.contains("&") || text.contains("<")), let data = text.data(using: .utf8),
           let decoded = try? NSAttributedString(
               data: data,
               options: [
                   .documentType: NSAttributedString.DocumentType.html,
                   .characterEncoding: String.Encoding.utf8.rawValue,
               ],
               documentAttributes: nil
           ).string
        {
            text = decoded
        }

        // Single-line tiles: collapse all whitespace/newlines to one space.
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Flattened tiles with stable source identity (block id + row within block).
    func displayableBlockTilesWithSource() -> [ChapterLayerBlockTileSource] {
        var out: [ChapterLayerBlockTileSource] = []
        let preferredMainKeys = ["word", "original", "arabic", "lemma", "source", "text", "phrase", "term"]
        let preferredSubKeys = ["translation", "english", "gloss", "meaning", "definition"]

        for block in chapterLayerBlocks {
            guard let details = block.details, !details.items.isEmpty else { continue }
            let pk = details.displayKeys?.primaryKey
            let sk = details.displayKeys?.subtitleKey

            for (rowIndex, row) in details.items.enumerated() {
                let mainRaw: String? = {
                    if let pk, let v = row.value(for: pk) { return v }
                    for k in preferredMainKeys {
                        if let v = row.value(for: k) { return v }
                    }
                    return row.firstNonEmptySortedValue
                }()

                let subRaw: String? = {
                    if let sk, let v = row.value(for: sk), v != mainRaw { return v }
                    for k in preferredSubKeys {
                        if let v = row.value(for: k), v != mainRaw { return v }
                    }
                    let sorted = row.fields.sorted { $0.key < $1.key }
                    for (_, v) in sorted {
                        let t = v.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !t.isEmpty, t != mainRaw else { continue }
                        return t
                    }
                    return nil
                }()

                let mainNorm = mainRaw.map { Self.normalizeBlockDisplayText($0) } ?? ""
                let subNorm = subRaw.map { Self.normalizeBlockDisplayText($0) }
                if mainNorm.isEmpty && (subNorm?.isEmpty ?? true) { continue }
                if mainNorm.isEmpty {
                    out.append(
                        ChapterLayerBlockTileSource(
                            blockId: block.id,
                            chapterLayerItemId: block.chapterLayerItemId,
                            rowIndexInBlock: rowIndex,
                            main: subNorm ?? "",
                            sub: nil
                        )
                    )
                } else {
                    out.append(
                        ChapterLayerBlockTileSource(
                            blockId: block.id,
                            chapterLayerItemId: block.chapterLayerItemId,
                            rowIndexInBlock: rowIndex,
                            main: mainNorm,
                            sub: subNorm
                        )
                    )
                }
            }
        }
        return out
    }

    /// Flattened tiles for bottom bar: all blocks on this item, in order, using each block’s `display_keys` when present.
    func displayableBlockTiles() -> [(main: String, sub: String?)] {
        displayableBlockTilesWithSource().map { ($0.main, $0.sub) }
    }

    var hasDisplayableChapterBlocks: Bool {
        !displayableBlockTiles().isEmpty
    }

    func resolvedBody(sublayerSelection: String?) -> String {
        guard let sel = sublayerSelection?.trimmingCharacters(in: .whitespacesAndNewlines), !sel.isEmpty else {
            return body
        }
        guard let match = subLayerItems.first(where: {
            $0.sublayerName.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(sel) == .orderedSame
        }) else {
            return body
        }
        let trimmed = match.body.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? body : match.body
    }

    func resolvedHint(sublayerSelection: String?) -> String? {
        guard let sel = sublayerSelection?.trimmingCharacters(in: .whitespacesAndNewlines), !sel.isEmpty else {
            return hint
        }
        guard let match = subLayerItems.first(where: {
            $0.sublayerName.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare(sel) == .orderedSame
        }) else {
            return hint
        }
        if let h = match.hint?.trimmingCharacters(in: .whitespacesAndNewlines), !h.isEmpty {
            return h
        }
        return hint
    }
}

// MARK: - Image chapters (read-only)

struct ChapterImageDTO: Decodable, Identifiable, Hashable {
    let id: Int
    let chapterId: Int
    let imageUrl: String
    let originalFilename: String?
    let position: Int?
}

struct ChapterImageOverlaysResponse: Decodable {
    let overlays: [ChapterImageOverlayDTO]
}

struct ChapterImageOverlayDTO: Decodable, Identifiable, Hashable {
    let id: Int
    let chapterImageId: Int
    let overlayType: String?
    let shape: [String: JSONValue]?
    let label: String?
    /// Primary API key `original`; older payloads used `original_arabic`.
    let original: String?
    let translation: String?
    let position: Int?

    private enum CodingKeys: String, CodingKey {
        case id, chapterImageId, overlayType, shape, label, translation, position
        case original
        case originalArabic = "original_arabic"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        chapterImageId = try c.decode(Int.self, forKey: .chapterImageId)
        overlayType = try c.decodeIfPresent(String.self, forKey: .overlayType)
        shape = try c.decodeIfPresent([String: JSONValue].self, forKey: .shape)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        translation = try c.decodeIfPresent(String.self, forKey: .translation)
        position = try c.decodeIfPresent(Int.self, forKey: .position)
        original = try c.decodeIfPresent(String.self, forKey: .original)
            ?? c.decodeIfPresent(String.self, forKey: .originalArabic)
    }
}

enum JSONValue: Decodable, Hashable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let v = try? container.decode(Bool.self) {
            self = .bool(v)
        } else if let v = try? container.decode(Double.self) {
            self = .number(v)
        } else if let v = try? container.decode(String.self) {
            self = .string(v)
        } else if let v = try? container.decode([String: JSONValue].self) {
            self = .object(v)
        } else if let v = try? container.decode([JSONValue].self) {
            self = .array(v)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value")
        }
    }
}

// MARK: - Layer quizzes

struct LayerQuiz: Decodable, Identifiable, Hashable {
    let id: Int
    let chapterLayerId: Int
    let title: String?
    let layerQuizQuestions: [LayerQuizQuestion]
}

struct LayerQuizQuestion: Decodable, Identifiable, Hashable {
    let id: Int
    let layerQuizId: Int
    let original: String?
    let english: String?
    let position: Int?
    let layerItemQuizAnswers: [LayerItemQuizAnswer]
}

struct LayerItemQuizAnswer: Decodable, Identifiable, Hashable {
    let id: Int
    let layerQuizQuestionId: Int
    let original: String?
    let english: String?
    let position: Int?
    let correct: Bool?
}
