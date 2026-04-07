import Foundation
import Combine
import SwiftUI

struct LocalBookmark: Identifiable, Codable, Hashable {
    let id: UUID
    /// Chapter this bookmark belongs to. Optional for backward-compatible decoding.
    let chapterId: Int?
    /// Optional per-block identity for block-level bookmarking.
    let chapterLayerBlockId: Int?
    /// Row within `ChapterLayerBlock.details.items` when multiple tiles share `chapterLayerBlockId`.
    let chapterLayerBlockRowIndex: Int?
    let chapterLayerItemId: Int
    let termArabic: String
    let termEnglish: String?
    let contextSnippet: String?
    let savedAt: Date
}

@MainActor
final class LocalBookmarksStore: ObservableObject {
    @Published private(set) var bookmarks: [LocalBookmark] = []

    private let defaultsKey = "local_bookmarks_v1"
    private var allBookmarks: [LocalBookmark] = []

    init() {
        load()
    }

    func contains(
        chapterId: Int,
        chapterLayerItemId: Int,
        blockId: Int,
        rowIndexInBlock: Int,
        termArabic: String
    ) -> Bool {
        allBookmarks.contains {
            matchesTile(
                $0,
                chapterId: chapterId,
                itemId: chapterLayerItemId,
                blockId: blockId,
                rowIndexInBlock: rowIndexInBlock,
                termArabic: termArabic
            )
        }
    }

    @discardableResult
    func toggle(_ bookmark: LocalBookmark, chapterId: Int) -> Bool {
        if let index = allBookmarks.firstIndex(where: {
            matchesTile(
                $0,
                chapterId: chapterId,
                itemId: bookmark.chapterLayerItemId,
                blockId: bookmark.chapterLayerBlockId,
                rowIndexInBlock: bookmark.chapterLayerBlockRowIndex,
                termArabic: bookmark.termArabic
            )
        }) {
            allBookmarks.remove(at: index)
            syncPublished()
            save()
            return false
        }

        let scoped = LocalBookmark(
            id: bookmark.id,
            chapterId: chapterId,
            chapterLayerBlockId: bookmark.chapterLayerBlockId,
            chapterLayerBlockRowIndex: bookmark.chapterLayerBlockRowIndex,
            chapterLayerItemId: bookmark.chapterLayerItemId,
            termArabic: bookmark.termArabic,
            termEnglish: bookmark.termEnglish,
            contextSnippet: bookmark.contextSnippet,
            savedAt: bookmark.savedAt
        )
        allBookmarks.insert(scoped, at: 0)
        syncPublished()
        save()
        return true
    }

    func delete(at offsets: IndexSet) {
        let toDelete = offsets.map { bookmarks[$0] }
        let ids = Set(toDelete.map(\.id))
        bookmarks.remove(atOffsets: offsets)
        allBookmarks.removeAll { ids.contains($0.id) }
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode([LocalBookmark].self, from: data) else {
            allBookmarks = []
            bookmarks = []
            return
        }
        allBookmarks = decoded.sorted { $0.savedAt > $1.savedAt }
        syncPublished()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(allBookmarks) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    private func syncPublished() {
        bookmarks = allBookmarks.sorted { $0.savedAt > $1.savedAt }
    }

    /// Same chapter / layer item / block; row disambiguates multiple tiles under one `chapter_layer_block`.
    /// Bookmarks saved before row indexing match on `termArabic` when `chapterLayerBlockRowIndex` is nil.
    private func matchesTile(
        _ b: LocalBookmark,
        chapterId: Int,
        itemId: Int,
        blockId: Int?,
        rowIndexInBlock: Int?,
        termArabic: String
    ) -> Bool {
        guard b.chapterId == chapterId, b.chapterLayerItemId == itemId else { return false }
        guard let blockId, b.chapterLayerBlockId == blockId else { return false }
        guard let rowIndexInBlock else {
            return b.chapterLayerBlockRowIndex == nil && b.termArabic == termArabic
        }
        if let savedRow = b.chapterLayerBlockRowIndex {
            return savedRow == rowIndexInBlock
        }
        return b.termArabic == termArabic
    }
}
