import SwiftUI

/// Settings: a persistent category sidebar with search, and a compact page of grouped native controls.
struct SettingsView: View {
    let model: AppModel

    @State private var category: SettingsCategory
    @State private var query: String
    @State private var highlighted: SettingsItem?
    @FocusState private var isSearchFocused: Bool

    init(model: AppModel, category: SettingsCategory = .general, query: String = "") {
        self.model = model
        _category = State(initialValue: category)
        _query = State(initialValue: query)
    }

    static let windowSize = CGSize(width: 680, height: 500)
    static let sidebarWidth: CGFloat = 190
    static let titleBarHeight: CGFloat = 32
    /// Top of the search field and the page title: clear of the traffic lights.
    static let headerTop: CGFloat = 44

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(
                category: $category,
                query: $query,
                highlighted: $highlighted,
                isSearchFocused: $isSearchFocused
            )
            .frame(width: Self.sidebarWidth)

            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(width: 1)
                .ignoresSafeArea()

            SettingsPage(category: category, highlighted: highlighted, model: model)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        // The fixed size excludes the title bar, which macOS adds on top; the content above
        // ignores the safe area, so it fills the whole window, under the traffic lights too.
        .frame(width: Self.windowSize.width, height: Self.windowSize.height - Self.titleBarHeight)
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .background { TransparentTitleBar() }
        .background {
            // ⌘F reaches the search field, as in other Mac settings windows.
            Button("Find") { isSearchFocused = true }
                .keyboardShortcut("f")
                .hidden()
        }
    }
}

// MARK: - Categories and search index

enum SettingsCategory: String, CaseIterable, Identifiable {
    case general, copying, recognition, privacy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .copying: "Copying"
        case .recognition: "Recognition"
        case .privacy: "Privacy"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .copying: "doc.on.doc"
        case .recognition: "text.viewfinder"
        case .privacy: "lock"
        }
    }
}

/// Every setting that search can find, with the words people might type for it.
enum SettingsItem: String, CaseIterable, Identifiable {
    case shortcut, menuBar, openAtLogin, sound
    case autoCopy, defaultFormat, afterCopying
    case languages
    case privacy, version

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shortcut: "Capture shortcut"
        case .menuBar: "Show in menu bar"
        case .openAtLogin: "Open at login"
        case .sound: "Play sound after capture"
        case .autoCopy: "Copy automatically"
        case .defaultFormat: "Default format"
        case .afterCopying: "After copying"
        case .languages: "Recognition languages"
        case .privacy: "How your captures are handled"
        case .version: "Version"
        }
    }

    var category: SettingsCategory {
        switch self {
        case .shortcut, .menuBar, .openAtLogin, .sound: .general
        case .autoCopy, .defaultFormat, .afterCopying: .copying
        case .languages: .recognition
        case .privacy, .version: .privacy
        }
    }

    private var keywords: [String] {
        switch self {
        case .shortcut: ["hot key", "hotkey", "keyboard", "key"]
        case .menuBar: ["menu bar", "status", "icon"]
        case .openAtLogin: ["login", "startup", "launch", "start"]
        case .sound: ["sound", "audio", "chime"]
        case .autoCopy: ["clipboard", "automatic", "auto"]
        case .defaultFormat: ["lines", "paragraphs", "format"]
        case .afterCopying: ["close", "window", "keep"]
        case .languages: ["language", "detect", "ocr", "vision"]
        case .privacy: ["privacy", "disk", "network", "analytics", "data"]
        case .version: ["version", "about", "update"]
        }
    }

    func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return false }
        return ([title, category.title] + keywords).contains { $0.localizedStandardContains(needle) }
    }

    static func results(for query: String) -> [SettingsItem] {
        allCases.filter { $0.matches(query) }
    }
}

// MARK: - Sidebar

private struct SettingsSidebar: View {
    @Binding var category: SettingsCategory
    @Binding var query: String
    @Binding var highlighted: SettingsItem?
    var isSearchFocused: FocusState<Bool>.Binding

    private var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingsSearchField(text: $query, isFocused: isSearchFocused)
                .padding(.horizontal, Metrics.sidebarInset)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    if isSearching {
                        results
                    } else {
                        ForEach(SettingsCategory.allCases) { item in
                            SidebarRow(title: item.title, symbol: item.symbol, isSelected: category == item) {
                                category = item
                                highlighted = nil
                            }
                        }
                    }
                }
                .padding(.horizontal, Metrics.sidebarInset - 4)
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.top, SettingsView.headerTop)
        .frame(maxHeight: .infinity, alignment: .top)
        .background { WindowMaterial().ignoresSafeArea() }
    }

    @ViewBuilder
    private var results: some View {
        let matches = SettingsItem.results(for: query)
        if matches.isEmpty {
            Text("No Results for “\(query.trimmingCharacters(in: .whitespaces))”")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 6)
                .padding(.top, 4)
                .accessibilityAddTraits(.updatesFrequently)
        } else {
            Text("Results")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.bottom, 2)
                .accessibilityAddTraits(.isHeader)
            ForEach(matches) { item in
                SidebarRow(title: item.title, symbol: item.category.symbol, isSelected: highlighted == item) {
                    category = item.category
                    highlighted = item
                }
                .help("\(item.category.title) › \(item.title)")
            }
        }
    }
}

/// A search field sized for the sidebar, with a clear button. Esc clears it.
private struct SettingsSearchField: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Search", text: $text)
                .textFieldStyle(.plain)
                .focused(isFocused)
                .onExitCommand { text = "" }
                .accessibilityLabel("Search settings")
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
                .accessibilityLabel("Clear search")
            }
        }
        .font(.body)
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// One compact navigation row: 13 pt label, 14 pt symbol in an 18 pt column, 28 pt tall, 8 pt corners.
struct SidebarRow: View {
    let title: String
    let symbol: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: Metrics.sidebarIconToLabel) {
                Image(systemName: symbol)
                    .font(.system(size: 14))
                    .frame(width: Metrics.sidebarIconColumn)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                Text(title)
                    .font(.body.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .frame(height: Metrics.sidebarRowHeight)
            .background(background, in: RoundedRectangle(cornerRadius: Metrics.sidebarRowRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Metrics.sidebarRowRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        if isSelected { return Palette.selection }
        return isHovered ? Palette.hover : .clear
    }
}

// MARK: - Pages

private struct SettingsPage: View {
    let category: SettingsCategory
    let highlighted: SettingsItem?
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(category.title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
                .frame(height: 28) // Same height as the search field, so the two share a row.
                .padding(.horizontal, 20)
                .padding(.top, SettingsView.headerTop)

            ScrollViewReader { proxy in
                Group {
                    switch category {
                    case .general: GeneralSettingsPage(model: model, launchAtLogin: model.launchAtLogin)
                    case .copying: CopyingSettingsPage()
                    case .recognition: RecognitionSettingsPage()
                    case .privacy: PrivacySettingsPage()
                    }
                }
                .formStyle(.grouped)
                .contentMargins(.top, 6, for: .scrollContent)
                .scrollEdgeEffectHidden(true, for: .top)
                .scrollContentBackground(.hidden) // One pane colour behind the title and the form.
                .scrollBounceBehavior(.basedOnSize)
                .onAppear { reveal(highlighted, with: proxy) }
                .onChange(of: highlighted) { _, item in reveal(item, with: proxy) }
            }
        }
        .id(category) // Each page starts at the top.
    }

    private func reveal(_ item: SettingsItem?, with proxy: ScrollViewProxy) {
        guard let item, item.category == category else { return }
        DispatchQueue.main.async { proxy.scrollTo(item, anchor: .center) }
    }
}

private struct GeneralSettingsPage: View {
    let model: AppModel
    let launchAtLogin: LaunchAtLoginService

    @AppStorage(PreferenceKey.playsCaptureSound) private var playsCaptureSound = true
    @AppStorage(PreferenceKey.showsMenuBarExtra) private var showsMenuBarExtra = true

    var body: some View {
        Form {
            Section {
                HStack(alignment: .center) {
                    Text("Capture shortcut")
                    Spacer(minLength: 12)
                    ShortcutRecorder(model: model)
                }
                .accessibilityElement(children: .contain)
                .id(SettingsItem.shortcut)
                if let problem = model.hotKeyProblem {
                    Label(problem.message, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                }
            } footer: {
                Text("Works from any app. Press Escape during a capture to cancel.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Play sound after capture", isOn: $playsCaptureSound)
                    .id(SettingsItem.sound)
                Toggle("Show in menu bar", isOn: $showsMenuBarExtra)
                    .id(SettingsItem.menuBar)
                Toggle("Open at login", isOn: Binding(
                    get: { launchAtLogin.isEnabled },
                    set: { launchAtLogin.setEnabled($0) }
                ))
                .id(SettingsItem.openAtLogin)
                if launchAtLogin.requiresApproval {
                    HStack {
                        Text("Allow TextPick in Login Items to finish.")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Open Login Items…") { launchAtLogin.openLoginItemsSettings() }
                    }
                    .font(.subheadline)
                }
                if let error = launchAtLogin.lastError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onAppear { launchAtLogin.refresh() }
    }
}

private struct CopyingSettingsPage: View {
    @AppStorage(PreferenceKey.defaultOutputMode) private var defaultMode: OutputMode = .preserveLines
    @AppStorage(PreferenceKey.closeWindowAfterCopy) private var closeAfterCopy = false
    @AppStorage(PreferenceKey.autoCopyMode) private var autoCopyMode = ""

    var body: some View {
        Form {
            Section {
                Picker("Copy automatically", selection: $autoCopyMode) {
                    Text("Off").tag("")
                    Text("As Lines").tag(OutputMode.preserveLines.rawValue)
                    Text("As Paragraphs").tag(OutputMode.combineParagraphs.rawValue)
                }
                .id(SettingsItem.autoCopy)
                Picker("Default format", selection: $defaultMode) {
                    ForEach(OutputMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .disabled(!autoCopyMode.isEmpty)
                .help(autoCopyMode.isEmpty ? "" : "Copy automatically sets the format.")
                .id(SettingsItem.defaultFormat)
                Picker("After copying", selection: $closeAfterCopy) {
                    Text("Keep the window open").tag(false)
                    Text("Close the window").tag(true)
                }
                .id(SettingsItem.afterCopying)
            } footer: {
                Text(autoCopyFooter)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var autoCopyFooter: String {
        guard let mode = OutputMode(rawValue: autoCopyMode) else {
            return "Recognized text opens in the review window, ready to edit and copy."
        }
        let format = mode == .preserveLines ? "with its line breaks" : "as paragraphs"
        return closeAfterCopy
            ? "Text is copied \(format) as soon as it’s recognized, and TextPick returns you to the app you were using."
            : "Text is copied \(format) as soon as it’s recognized. The review window still opens for edits."
    }
}

private struct RecognitionSettingsPage: View {
    @AppStorage(PreferenceKey.detectsLanguageAutomatically) private var detectsAutomatically = true
    @AppStorage(PreferenceKey.preferredLanguages) private var storedLanguages = ""
    @State private var supportedLanguages: [LanguageOption] = []

    var body: some View {
        Form {
            Section {
                Picker("Language", selection: $detectsAutomatically) {
                    Text("Detect automatically").tag(true)
                    Text("Prefer specific languages").tag(false)
                }
                .pickerStyle(.radioGroup)
                .id(SettingsItem.languages)

                if !detectsAutomatically {
                    ForEach(supportedLanguages) { option in
                        Toggle(option.name, isOn: binding(for: option.id))
                            .toggleStyle(.checkbox)
                    }
                }
            } footer: {
                Text(detectsAutomatically
                     ? "Vision identifies the language of the captured text, including mixed-language text."
                     : "Languages are tried in the order you select them. With none selected, detection is automatic.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .task {
            let languages = TextRecognitionService.supportedLanguages()
            let locale = Locale.current
            // Short names ("English", "Chinese, Traditional"); fall back to the full form only when two collide.
            let shortNames = languages.map { locale.localizedString(forIdentifier: $0.minimalIdentifier) ?? $0.minimalIdentifier }
            supportedLanguages = zip(languages, shortNames).map { language, shortName in
                let isAmbiguous = shortNames.filter { $0 == shortName }.count > 1
                let name = isAmbiguous
                    ? locale.localizedString(forIdentifier: language.maximalIdentifier) ?? shortName
                    : shortName
                return LanguageOption(id: language.maximalIdentifier, name: name)
            }
        }
    }

    private var selected: [String] {
        Preferences.decodeLanguages(storedLanguages)
    }

    private func binding(for identifier: String) -> Binding<Bool> {
        Binding(
            get: { selected.contains(identifier) },
            set: { isOn in
                var current = selected.filter { $0 != identifier }
                if isOn { current.append(identifier) }
                storedLanguages = Preferences.encodeLanguages(current)
            }
        )
    }
}

private struct PrivacySettingsPage: View {
    var body: some View {
        Form {
            Section {
                Label {
                    Text("Text recognition runs entirely on this Mac using Apple’s Vision framework. Captured images stay in memory only while you review them, are never written to disk, and nothing is sent over the network. TextPick collects no analytics.")
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lock.shield")
                }
                .foregroundStyle(.secondary)
                .id(SettingsItem.privacy)
            }

            Section {
                LabeledContent("Version") {
                    Text(AppVersion.marketing)
                        .monospacedDigit()
                        .textSelection(.enabled)
                }
                .id(SettingsItem.version)
            } footer: {
                Text("Update checks are the only network use. Check for Updates is in the TextPick menu.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct LanguageOption: Identifiable, Hashable {
    let id: String
    let name: String
}
