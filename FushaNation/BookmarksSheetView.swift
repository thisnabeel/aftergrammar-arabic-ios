import SwiftUI

struct BookmarksSheetView: View {
    @ObservedObject var store: LocalBookmarksStore
    var onSelectBookmark: (LocalBookmark) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        List {
            if store.bookmarks.isEmpty {
                Text("No bookmarks yet. Tap the bookmark on a word block at the bottom of the reader to save one.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.72) : AppTheme.textSecondary)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(store.bookmarks) { bookmark in
                    Button {
                        onSelectBookmark(bookmark)
                    } label: {
                        bookmarkRowCard(bookmark)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                .onDelete(perform: store.delete)
            }
        }
        .scrollContentBackground(.hidden)
        .background(colorScheme == .dark ? Color(white: 0.1) : AppTheme.background)
        .navigationTitle("Bookmarks")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(colorScheme == .dark ? Color.white : AppTheme.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(colorScheme == .dark ? Color.white.opacity(0.16) : Color.white.opacity(0.92))
                    .clipShape(Capsule(style: .continuous))
            }
        }
    }

    @ViewBuilder
    private func bookmarkRowCard(_ bookmark: LocalBookmark) -> some View {
        let line = bookmark.contextSnippet?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 0) {
                Spacer(minLength: 0)
                Text(bookmark.termArabic)
                    .font(ArabicTypography.swiftUIFont(size: 15).weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(blockWordPillBackground)
                    .clipShape(Capsule(style: .continuous))
            }
            .environment(\.layoutDirection, .rightToLeft)

            if !line.isEmpty {
                Text(line)
                    .font(ArabicTypography.swiftUIFont(size: 22).weight(.medium))
                    .foregroundStyle(colorScheme == .dark ? Color.white : AppTheme.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.layoutDirection, .rightToLeft)
            } else if let en = bookmark.termEnglish?.trimmingCharacters(in: .whitespacesAndNewlines), !en.isEmpty {
                Text(en)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.75) : AppTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack {
                Text(bookmarkRelativeTime(bookmark.savedAt))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.5) : AppTheme.textSecondary)
                Spacer(minLength: 0)
            }

            Rectangle()
                .fill(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.07))
                .frame(height: 1)
        }
        .padding(16)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05), lineWidth: 1)
        )
        // Full card is tappable (not just text glyphs / pill).
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var cardBackground: Color {
        colorScheme == .dark ? Color(white: 0.14) : Color.white
    }

    private var blockWordPillBackground: Color {
        colorScheme == .dark ? AppTheme.hintHighlight.opacity(0.88) : AppTheme.hintHighlight
    }

    private func bookmarkRelativeTime(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return "~ " + f.localizedString(for: date, relativeTo: Date())
    }
}

struct BookmarkSavedToast: View {
    let text: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "bookmark.fill")
                .font(.system(size: 14, weight: .semibold))
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(colorScheme == .dark ? Color.white : AppTheme.textPrimary)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(colorScheme == .dark ? Color.white.opacity(0.16) : Color.white.opacity(0.94))
        .clipShape(Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.2) : Color.black.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.08), radius: 8, x: 0, y: 4)
    }
}
