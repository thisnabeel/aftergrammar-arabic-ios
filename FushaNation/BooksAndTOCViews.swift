import PostHog
import SwiftUI
import UIKit

/// Secondary line under TOC titles; scales with content font but stays readable.
private func tocSubtitleFontSize(for contentPt: CGFloat) -> CGFloat {
    max(14, min(38, contentPt * 0.78))
}

/// True when the title is mostly Latin letters (English, etc.); Arabic-script titles stay RTL-aligned.
private func isPrimarilyLatinTitle(_ title: String) -> Bool {
    var latin = 0
    var arabic = 0
    for u in title.unicodeScalars {
        let v = u.value
        if (0x0041...0x005A).contains(v) || (0x0061...0x007A).contains(v) {
            latin += 1
        } else if isArabicScriptScalarValue(v) {
            arabic += 1
        }
    }
    if arabic == 0 && latin > 0 { return true }
    if latin == 0 && arabic > 0 { return false }
    return latin > arabic
}

private func isArabicScriptScalarValue(_ v: UInt32) -> Bool {
    (0x0600...0x06FF).contains(v)
        || (0x0750...0x077F).contains(v)
        || (0x08A0...0x08FF).contains(v)
        || (0xFB50...0xFDFF).contains(v)
        || (0xFE70...0xFEFF).contains(v)
}

/// Latin-primary list rows: hide the default RTL-placed disclosure and draw a trailing forward chevron instead.
private extension View {
    @ViewBuilder
    func fushaLatinPrimaryNavigationLinkChrome(title: String) -> some View {
        if isPrimarilyLatinTitle(title) {
            self
                .navigationLinkIndicatorVisibility(.hidden)
                .environment(\.layoutDirection, .leftToRight)
        } else {
            self
        }
    }
}

/// Opens `ChapterReaderView` when the user picks a bookmark that has a chapter id.
private struct BookmarkChapterOpen: Identifiable {
    let id = UUID()
    let chapterId: Int
    let chapterLayerItemId: Int
}

private struct GlobalBookmarksFromCatalogModifier: ViewModifier {
    @EnvironmentObject private var bookmarksStore: LocalBookmarksStore
    @EnvironmentObject private var subscriptionStore: SubscriptionStore
    @EnvironmentObject private var appSettings: AppSettings
    @Binding var bookmarksSheetPresented: Bool
    @Binding var bookmarkChapterOpen: BookmarkChapterOpen?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $bookmarksSheetPresented) {
                NavigationStack {
                    BookmarksSheetView(store: bookmarksStore) { bookmark in
                        bookmarksSheetPresented = false
                        if let cid = bookmark.chapterId {
                            bookmarkChapterOpen = BookmarkChapterOpen(
                                chapterId: cid,
                                chapterLayerItemId: bookmark.chapterLayerItemId
                            )
                        }
                    }
                }
                .environmentObject(bookmarksStore)
            }
            .sheet(item: $bookmarkChapterOpen) { payload in
                NavigationStack {
                    ChapterReaderView(
                        chapterId: payload.chapterId,
                        breadcrumbTitles: [],
                        listContextTitle: "",
                        initialSelectedLayerItemId: payload.chapterLayerItemId
                    )
                    .environmentObject(subscriptionStore)
                    .environmentObject(appSettings)
                    .environmentObject(bookmarksStore)
                }
            }
    }
}

private extension View {
    func fushaGlobalBookmarksFromCatalog(
        bookmarksSheetPresented: Binding<Bool>,
        bookmarkChapterOpen: Binding<BookmarkChapterOpen?>
    ) -> some View {
        modifier(
            GlobalBookmarksFromCatalogModifier(
                bookmarksSheetPresented: bookmarksSheetPresented,
                bookmarkChapterOpen: bookmarkChapterOpen
            )
        )
    }
}

struct BooksRootView: View {
    @State private var books: [ChapterNode] = []
    @State private var loadState: LoadState = .idle
    @State private var comingSoonInterest: ComingSoonInterestPresentation?
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var appSettings: AppSettings
    @State private var bookmarksSheetPresented = false
    @State private var bookmarkChapterOpen: BookmarkChapterOpen?

    private enum LoadState {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    var body: some View {
        Group {
            switch loadState {
            case .idle, .loading:
                ProgressView("Loading…")
                    .tint(AppTheme.forestGreen)
            case .failed(let message):
                ScrollView {
                    ContentUnavailableView(
                        "Couldn’t load books",
                        systemImage: "exclamationmark.triangle",
                        description: Text(message)
                    )
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 380)
                }
                .refreshable {
                    await refreshChapters()
                }
            case .loaded:
                Group {
                    if books.isEmpty {
                        ScrollView {
                            ContentUnavailableView(
                                "No books",
                                systemImage: "book.closed",
                                description: Text("Pull down to reload the catalog.")
                            )
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 380)
                        }
                    } else {
                        List(books) { book in
                            Group {
                                if book.comingSoon {
                                    Button {
                                        comingSoonInterest = ComingSoonInterestPresentation(chapterTitle: book.title)
                                    } label: {
                                        selectionRow(
                                            title: book.title,
                                            description: book.description,
                                            tier: book.tier,
                                            comingSoon: true,
                                            colorScheme: colorScheme,
                                            titleFontSize: appSettings.contentFontSize,
                                            subtitleFontSize: tocSubtitleFontSize(for: appSettings.contentFontSize)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    NavigationLink {
                                        ChapterTOCView(node: book)
                                    } label: {
                                        selectionRow(
                                            title: book.title,
                                            description: book.description,
                                            tier: book.tier,
                                            comingSoon: false,
                                            colorScheme: colorScheme,
                                            titleFontSize: appSettings.contentFontSize,
                                            subtitleFontSize: tocSubtitleFontSize(for: appSettings.contentFontSize),
                                            showsListForwardChevron: isPrimarilyLatinTitle(book.title)
                                        )
                                    }
                                    .fushaLatinPrimaryNavigationLinkChrome(title: book.title)
                                }
                            }
                            .listRowBackground(listRowBackground)
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                        .fushaBooksListSeparatorAppearance()
                    }
                }
                .refreshable {
                    await refreshChapters()
                }
            }
        }
        .fushaNavigationTitle(
            ancestors: [],
            title: "Fusha Nation",
            showsHamburger: true,
            onOpenBookmarks: { bookmarksSheetPresented = true }
        )
        .fushaGlobalBookmarksFromCatalog(
            bookmarksSheetPresented: $bookmarksSheetPresented,
            bookmarkChapterOpen: $bookmarkChapterOpen
        )
        .environment(\.layoutDirection, .rightToLeft)
        .background(screenBackground)
        .task {
            await load()
        }
        .sheet(item: $comingSoonInterest) { payload in
            ComingSoonInterestSheet(chapterTitle: payload.chapterTitle) {
                comingSoonInterest = nil
            }
        }
    }

    private var screenBackground: Color {
        colorScheme == .dark ? Color.black : AppTheme.background
    }

    private var listRowBackground: Color {
        colorScheme == .dark ? Color.white.opacity(0.08) : AppTheme.listRow
    }

    private func load() async {
        loadState = .loading
        do {
            let tree = try await ChapterAPI.fetchChapterTree()
            books = Self.filteredRootBooks(from: tree)
            loadState = .loaded
        } catch {
            loadState = .failed(error.localizedDescription)
        }
    }

    /// Pull-to-refresh: refetch without replacing the screen with the full-screen loading state.
    private func refreshChapters() async {
        do {
            let tree = try await ChapterAPI.fetchChapterTree()
            let next = Self.filteredRootBooks(from: tree)
            await MainActor.run {
                books = next
                loadState = .loaded
            }
        } catch {
            await MainActor.run {
                if books.isEmpty {
                    loadState = .failed(error.localizedDescription)
                }
            }
        }
    }

    private static func filteredRootBooks(from tree: [ChapterNode]) -> [ChapterNode] {
        tree
            .filter { $0.chapterId == nil && !$0.hidden }
            .sorted { $0.position < $1.position }
    }
}

struct ChapterTOCView: View {
    let node: ChapterNode
    /// Titles from the root book down through each nested TOC parent (excludes `node`).
    var ancestorTitles: [String] = []
    @EnvironmentObject private var subscriptionStore: SubscriptionStore
    @EnvironmentObject private var appSettings: AppSettings
    @Environment(\.colorScheme) private var colorScheme
    @State private var paywallPresented = false
    @State private var comingSoonInterest: ComingSoonInterestPresentation?
    @State private var bookmarksSheetPresented = false
    @State private var bookmarkChapterOpen: BookmarkChapterOpen?

    private var visibleChildren: [ChapterNode] {
        node.visibleChildren
    }

    var body: some View {
        Group {
            if visibleChildren.isEmpty {
                ContentUnavailableView(
                    "No sections",
                    systemImage: "list.bullet",
                    description: Text("This book has no chapters yet.")
                )
            } else {
                List(visibleChildren) { child in
                    Group {
                        if child.comingSoon {
                            Button {
                                comingSoonInterest = ComingSoonInterestPresentation(chapterTitle: child.title)
                            } label: {
                                selectionRow(
                                    title: child.title,
                                    description: child.description,
                                    tier: child.tier,
                                    comingSoon: true,
                                    colorScheme: colorScheme,
                                    titleFontSize: appSettings.contentFontSize,
                                    subtitleFontSize: tocSubtitleFontSize(for: appSettings.contentFontSize)
                                )
                            }
                            .buttonStyle(.plain)
                        } else if child.children.isEmpty {
                            if child.isPremiumTier && !subscriptionStore.isSubscribed {
                                Button {
                                    paywallPresented = true
                                } label: {
                                    selectionRow(
                                        title: child.title,
                                        description: child.description,
                                        tier: child.tier,
                                        comingSoon: false,
                                        colorScheme: colorScheme,
                                        titleFontSize: appSettings.contentFontSize,
                                        subtitleFontSize: tocSubtitleFontSize(for: appSettings.contentFontSize)
                                    )
                                }
                                .buttonStyle(.plain)
                            } else {
                                NavigationLink {
                                    ChapterReaderView(
                                        chapterId: child.id,
                                        breadcrumbTitles: ancestorTitles + [node.title],
                                        listContextTitle: child.title
                                    )
                                } label: {
                                    selectionRow(
                                        title: child.title,
                                        description: child.description,
                                        tier: child.tier,
                                        comingSoon: false,
                                        colorScheme: colorScheme,
                                        titleFontSize: appSettings.contentFontSize,
                                        subtitleFontSize: tocSubtitleFontSize(for: appSettings.contentFontSize),
                                        showsListForwardChevron: isPrimarilyLatinTitle(child.title)
                                    )
                                }
                                .fushaLatinPrimaryNavigationLinkChrome(title: child.title)
                            }
                        } else {
                            NavigationLink {
                                ChapterTOCView(node: child, ancestorTitles: ancestorTitles + [node.title])
                            } label: {
                                selectionRow(
                                    title: child.title,
                                    description: child.description,
                                    tier: child.tier,
                                    comingSoon: false,
                                    colorScheme: colorScheme,
                                    titleFontSize: appSettings.contentFontSize,
                                    subtitleFontSize: tocSubtitleFontSize(for: appSettings.contentFontSize),
                                    showsListForwardChevron: isPrimarilyLatinTitle(child.title)
                                )
                            }
                            .fushaLatinPrimaryNavigationLinkChrome(title: child.title)
                        }
                    }
                    .listRowBackground(listRowBackground)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .fushaBooksListSeparatorAppearance()
            }
        }
        .fushaNavigationTitle(
            ancestors: ancestorTitles,
            title: node.title,
            showsHamburger: true,
            onOpenBookmarks: { bookmarksSheetPresented = true }
        )
        .fushaGlobalBookmarksFromCatalog(
            bookmarksSheetPresented: $bookmarksSheetPresented,
            bookmarkChapterOpen: $bookmarkChapterOpen
        )
        .onAppear {
            if ancestorTitles.isEmpty {
                PostHogSDK.shared.capture("book_selected", properties: [
                    "book_title": node.title,
                    "book_tier": node.tier ?? "free",
                ])
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .background(screenBackground)
        .sheet(isPresented: $paywallPresented) {
            PaywallView()
                .environmentObject(subscriptionStore)
        }
        .sheet(item: $comingSoonInterest) { payload in
            ComingSoonInterestSheet(chapterTitle: payload.chapterTitle) {
                comingSoonInterest = nil
            }
        }
    }

    private var screenBackground: Color {
        colorScheme == .dark ? Color.black : AppTheme.background
    }

    private var listRowBackground: Color {
        colorScheme == .dark ? Color.white.opacity(0.08) : AppTheme.listRow
    }
}

private struct ComingSoonInterestPresentation: Identifiable {
    let id = UUID()
    let chapterTitle: String
}

private struct ComingSoonInterestSheet: View {
    let chapterTitle: String
    let onDismiss: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var buttonBobPhase = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(chapterTitle)
                        .font(.body.weight(.semibold))
                        .multilineTextAlignment(.leading)
                    Text("Coming soon! If you really are looking forward to this then let us know and I will get to it sooner.")
                        .font(.body)
                        .multilineTextAlignment(.leading)
                    (
                        Text("Tap the green button below")
                            .font(.body.weight(.semibold))
                            + Text(" to tell me you're excited—that bumps it up on my priority list.")
                            .font(.body)
                    )
                    .multilineTextAlignment(.leading)
                }
                .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.92) : AppTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                Button {
                    // PostHog: Track coming-soon interest expressed
                    PostHogSDK.shared.capture("coming_soon_interest_expressed", properties: [
                        "chapter_title": chapterTitle,
                    ])
                    onDismiss()
                    dismiss()
                } label: {
                    Text("I'm really excited about this one!")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.forestGreen)
                .offset(y: reduceMotion ? 0 : (buttonBobPhase ? -5 : 5))
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: true)) {
                        buttonBobPhase = true
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(colorScheme == .dark ? Color(white: 0.11) : Color(UIColor.systemGroupedBackground))
            .navigationTitle("Coming soon")
            .navigationBarTitleDisplayMode(.inline)
        }
        .environment(\.layoutDirection, .leftToRight)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

// Shared row for books list and every TOC level.
private func selectionRow(
    title: String,
    description: String?,
    tier: String?,
    comingSoon: Bool,
    colorScheme: ColorScheme,
    titleFontSize: CGFloat,
    subtitleFontSize: CGFloat,
    showsListForwardChevron: Bool = false
) -> some View {
    let isLatin = isPrimarilyLatinTitle(title)
    let hAlign: HorizontalAlignment = isLatin ? .leading : .trailing
    let textAlign: TextAlignment = isLatin ? .leading : .trailing
    let stackAlign: Alignment = isLatin ? .topLeading : .topTrailing

    return ZStack(alignment: stackAlign) {
        VStack(alignment: hAlign, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if isLatin {
                    Text(title)
                        .font(ArabicTypography.swiftUIFont(size: titleFontSize))
                        .foregroundStyle(colorScheme == .dark ? Color.white : AppTheme.textPrimary)
                        .multilineTextAlignment(textAlign)
                        .lineLimit(4)
                        .minimumScaleFactor(0.8)
                    if comingSoon {
                        ComingSoonPill(colorScheme: colorScheme)
                    }
                    TierPill(tier: tier, colorScheme: colorScheme)
                    Spacer(minLength: 0)
                    if showsListForwardChevron {
                        Image(systemName: "chevron.forward")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.38) : Color.secondary)
                            .padding(.leading, 2)
                            .accessibilityHidden(true)
                    }
                } else {
                    Spacer(minLength: 0)
                    if comingSoon {
                        ComingSoonPill(colorScheme: colorScheme)
                    }
                    TierPill(tier: tier, colorScheme: colorScheme)
                    Text(title)
                        .font(ArabicTypography.swiftUIFont(size: titleFontSize))
                        .foregroundStyle(colorScheme == .dark ? Color.white : AppTheme.textPrimary)
                        .multilineTextAlignment(textAlign)
                        .lineLimit(4)
                        .minimumScaleFactor(0.8)
                }
            }
            if let d = description, !d.isEmpty {
                Text(d)
                    .font(ArabicTypography.swiftUIFont(size: subtitleFontSize))
                    .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.72) : AppTheme.textSecondary)
                    .multilineTextAlignment(textAlign)
                    .lineLimit(4)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: isLatin ? .leading : .trailing)
    }
    .padding(.vertical, 14)
    .frame(maxWidth: .infinity, alignment: isLatin ? .leading : .trailing)
    .contentShape(Rectangle())
    // Fixed LTR stack order so we control physical left vs right regardless of app RTL.
    .environment(\.layoutDirection, .leftToRight)
    // Default List separators align to label bounds; stretch to the row’s full width.
    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    .alignmentGuide(.listRowSeparatorTrailing) { d in d.width }
}

/// `List` + `NavigationLink` under RTL often shortens the system separator; pin separators to the full cell width.
private struct BooksListSeparatorAppearanceModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .onAppear {
                UITableView.appearance().separatorInset = .zero
                UITableView.appearance().separatorInsetReference = .fromCellEdges
            }
    }
}

private extension View {
    func fushaBooksListSeparatorAppearance() -> some View {
        modifier(BooksListSeparatorAppearanceModifier())
    }
}

private struct ComingSoonPill: View {
    let colorScheme: ColorScheme

    var body: some View {
        Text("COMING SOON")
            .font(.system(size: 11, weight: .semibold))
            .tracking(0.3)
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(background)
            .overlay(
                Capsule(style: .continuous)
                    .stroke(border, lineWidth: 1)
            )
            .clipShape(Capsule(style: .continuous))
    }

    private var background: Color {
        colorScheme == .dark
            ? Color(red: 0.22, green: 0.22, blue: 0.38).opacity(0.75)
            : Color(red: 0.93, green: 0.92, blue: 0.99)
    }

    private var foreground: Color {
        colorScheme == .dark
            ? Color(red: 0.82, green: 0.8, blue: 1)
            : Color(red: 0.32, green: 0.28, blue: 0.55)
    }

    private var border: Color {
        colorScheme == .dark ? Color.white.opacity(0.16) : Color(red: 0.55, green: 0.48, blue: 0.88).opacity(0.35)
    }
}

private struct TierPill: View {
    let tier: String?
    let colorScheme: ColorScheme

    var body: some View {
        Group {
            if let style = TierStyle(rawTier: tier) {
                Text(style.label)
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.3)
                    .textCase(.uppercase)
                    .foregroundStyle(style.foreground(colorScheme: colorScheme))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(style.background(colorScheme: colorScheme))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(style.border(colorScheme: colorScheme), lineWidth: 1)
                    )
                    .clipShape(Capsule(style: .continuous))
            }
        }
    }

    private enum TierStyle {
        case premium
        case free

        init?(rawTier: String?) {
            guard let t = rawTier?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
            switch t.lowercased() {
            case "premium": self = .premium
            case "free": self = .free
            default: return nil
            }
        }

        var label: String {
            switch self {
            case .premium: return "Premium"
            case .free: return "Free"
            }
        }

        func background(colorScheme: ColorScheme) -> Color {
            switch self {
            case .premium:
                return colorScheme == .dark
                    ? Color(red: 0.42, green: 0.32, blue: 0.12).opacity(0.55)
                    : Color(red: 0.98, green: 0.93, blue: 0.78)
            case .free:
                return colorScheme == .dark
                    ? Color(red: 0.15, green: 0.32, blue: 0.22).opacity(0.65)
                    : Color(red: 0.88, green: 0.96, blue: 0.91)
            }
        }

        func foreground(colorScheme: ColorScheme) -> Color {
            switch self {
            case .premium:
                return colorScheme == .dark ? Color(red: 1, green: 0.92, blue: 0.55) : Color(red: 0.45, green: 0.32, blue: 0.08)
            case .free:
                return colorScheme == .dark ? Color(red: 0.75, green: 0.92, blue: 0.78) : Color(red: 0.05, green: 0.38, blue: 0.22)
            }
        }

        func border(colorScheme: ColorScheme) -> Color {
            switch self {
            case .premium:
                return colorScheme == .dark ? Color.white.opacity(0.14) : Color(red: 0.75, green: 0.58, blue: 0.2).opacity(0.35)
            case .free:
                return colorScheme == .dark ? Color.white.opacity(0.12) : Color(red: 0.2, green: 0.55, blue: 0.35).opacity(0.25)
            }
        }
    }
}
