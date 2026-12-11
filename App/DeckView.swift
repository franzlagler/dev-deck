import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

/// What is selected in the sidebar.
enum SidebarSelection: Hashable {
    case slide(Slide.ID)
}

/// Main window of a deck: on the left the slides as thumbnails, in the middle the editing,
/// on the right the collapsible media.
struct DeckView: View {
    @Binding var deck: Deck
    /// Saved deck file for "Teilen"; `nil` as long as the deck was never saved.
    var fileURL: URL? = nil
    @State private var selection: SidebarSelection?
    /// "findings" tab: overall overview instead of the slide's findings. A new slide selection switches back.
    @State private var findingsTotal = false
    /// Most recently selected slide – reference for new slides and the start of the talk.
    @State private var lastSlide: Slide.ID?
    /// Is the media area on the right expanded?
    /// Inspector on the right: notes, background and media of the slide.
    @SceneStorage("inspectorOpen") private var inspectorOpen = false
    @SceneStorage("inspectorPart") private var inspectorPart = InspectorPart.findings
    @State private var codeBlockDialog = false
    /// Inserting elements at the cursor position (Scheibe 18).
    @State private var editor = EditorState()
    @State private var elementGallery = false
    @State private var imageDialog: Bool?   // true = with caption
    @State private var videoDialog = false
    @State private var tablesDialog = false
    @State private var calloutDialog = false
    /// Theme library as a modal over this window.
    @State private var themesOpen = false
    /// Insert ▸ Add Media: opens the media area and there the file picker.
    @State private var mediaImport = false
    /// Teilen ▸ Kopie senden … (choose format, then Mail, Messages, AirDrop …)
    @State private var copySend = false
    @State private var presentWarning = false
    /// Number of open problems when the talk starts – only for the warning message; it is not computed on every rebuild.
    @State private var openProblemsOnStart = 0
    /// Open layouts gallery and the slide after which the new one is inserted.
    @State private var layoutsGallery = false
    /// Layout "Vollbild" chosen: first choose the image, then the slide is created (ADR 0027).
    @State private var fullscreenDialog = false
    @State private var layoutsReference: Slide.ID?
    @State private var agentWindow: DeckWindow?
    /// What the agent is doing right now – for frame, note and announcement (setting "Mark window").
    @State private var agentHint: AgentHint?
    @AppStorage(Setting.agentMarker) private var agentMarker = true
    @Environment(\.controlActiveState) private var windowState
    @Environment(\.openWindow) private var openWindow

    /// Remembers the findings of each slide: While typing, only the changed slide is re-checked, not the whole deck.
    @State private var findingsStorage = FindingsStorage()
    private var findings: [Finding] { findingsStorage.check(deck) }
    private var referenceErrors: [ReferenceErrors] { ReferenceCheck.check(deck) }

    private var selectedSlide: Slide.ID? {
        if case .slide(let id) = selection { id } else { nil }
    }

    private var selectedIndex: Int? {
        deck.slides.firstIndex { $0.id == selectedSlide }
    }

    private var targetSlide: Slide.ID? {
        let candidate = selectedSlide ?? lastSlide
        return deck.slides.contains { $0.id == candidate } ? candidate : nil
    }

    var body: some View {
        withDialogs(window)
    }

    /// Window structure: slides, editing, media, toolbar and agent marker.
    private var window: some View {
        NavigationSplitView {
            Sidebar(deck: $deck, selection: $selection, targetSlide: targetSlide, newSlide: newSlide(by:),
                         findings: findings, referenceErrors: referenceErrors)
                .navigationSplitViewColumnWidth(min: 180, ideal: 240, max: 360)
        } detail: {
            detail
                .safeAreaInset(edge: .top, spacing: 0) {
                    ThemeHintBar(deck: $deck,
                                       contrastFindings: findings.filter { $0.concernsDeck && $0.rule == .contrast })
                }
        }
        .inspector(isPresented: $inspectorOpen) {
            inspector
                .inspectorColumnWidth(min: 280, ideal: 340, max: 460)
        }
        .toolbar { toolbar }
        // The Theme management lives in the window, not as a sheet: Toolbar and content behind it are locked while it is open.
        .disabled(themesOpen)
        .overlay { if agentMarker, agentHint != nil { AgentFrame() } }
        .overlay(alignment: .bottom) {
            if agentMarker, let agentHint { AgentPill(hint: agentHint).padding(.bottom, 14) }
        }
        .animation(.easeInOut(duration: 0.2), value: agentHint?.id)
        .overlay { Dimming(visible: modalOpen) }
    }

    /// A dialog (sheet) or the Theme management is open: The deck window behind it is dimmed, as in Keynote.
    private var modalOpen: Bool {
        codeBlockDialog || imageDialog != nil || fullscreenDialog || copySend || tablesDialog || calloutDialog || videoDialog || themesOpen
    }

    /// Dialogs, exports and lifecycle – separated so that the compiler checks the structure in a reasonable time.
    private func withDialogs(_ content: some View) -> some View {
        content
        .alert("Present anyway?", isPresented: $presentWarning) {
            Button("Show findings") { showInspector(.findings) }
            Button("Present Anyway") { present() }
            Button("Cancel", role: .cancel) {}
        } message: {
            let count = openProblemsOnStart
            Text(count == 1 ? "The deck has one open problem (issues, broken references or step errors)."
                             : "The deck has \(count) open problems (issues, broken references or step errors).")
        }
        .sheet(isPresented: $codeBlockDialog) {
            CodeBlockDialog { block in addA(block) }
        }
        .sheet(isPresented: Binding(get: { imageDialog != nil }, set: { if !$0 { imageDialog = nil } })) {
            ImageDialog(deck: $deck, withCaption: imageDialog ?? false,
                       openMedia: { showInspector(.media) }) { html in addA(html) }
        }
        .sheet(isPresented: $fullscreenDialog) {
            ImageDialog(deck: $deck, withCaption: true, openMedia: { showInspector(.media) },
                       asFullscreen: { title, medium, caption in
                           selection = .slide(deck.newFullscreenSlide(by: layoutsReference, title: title, medium: medium,
                                                                   caption: caption))
                       }) { _ in }
        }
        .sheet(isPresented: $copySend) {
            ShareDialog(deck: $deck)
        }
        .sheet(isPresented: $tablesDialog) {
            TablesDialog(deck: deck) { html in addA(html) }
        }
        .sheet(isPresented: $calloutDialog) {
            CalloutDialog(deck: deck) { html in addA(html) }
        }
        .sheet(isPresented: $videoDialog) {
            VideoDialog(deck: $deck, openMedia: { showInspector(.media) }) { html in addA(html) }
        }
        .focusedSceneValue(\.deckActions, actions)
        .environment(\.themesManage, ThemesManageAction { themesOpen = true })
        .overlay {
            if themesOpen {
                ThemeManagement(modal: true) { themesOpen = false }
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: themesOpen)
        .onAppear {
            if selection == nil, let first = deck.slides.first { selection = .slide(first.id) }
            reportOnAgent()
            LastActiveDeck.shared.theme = deck.theme
            let open = openWindow
            ClassesReference.open = { open(id: ClassesReference.windowID) }
        }
        .onDisappear {
            if let agentWindow { MCPIntegration.shared.remove(agentWindow.id) }
        }
        .onChange(of: windowState) { _, state in
            if state == .key, let agentWindow { MCPIntegration.shared.activate(agentWindow.id) }
            // The class reference shows examples in the Theme of the active deck.
            if state == .key { LastActiveDeck.shared.theme = deck.theme }
        }
        .onChange(of: deck.theme) { _, new in
            if windowState == .key { LastActiveDeck.shared.theme = new }
        }
        .onChange(of: selection) { alt, new in
            if case .slide(let id) = new { lastSlide = id }
            findingsTotal = false
            // Setting "Indent HTML when leaving the slide": indent the slide being left according to its nesting.
            if Setting.indentOnLeaving, alt != new, case .slide(let leaving)? = alt,
               let index = deck.slides.firstIndex(where: { $0.id == leaving }) {
                let indented = HTMLFormat.indent(deck.slides[index].html)
                if indented != deck.slides[index].html { deck.slides[index].html = indented }
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .slide where selectedIndex != nil:
            let index = selectedIndex!
            let id = deck.slides[index].id
            SlideEditing(deck: deck, slide: $deck.slides[index],
                             editor: editor,
                             setBackground: { setBackground(.image($0), for: id) },
                             mediumAdd: { showInspector(.media); mediaImport = true })
        default:
            ContentUnavailableView {
                Label(deck.slides.isEmpty ? "No slides" : "Nothing selected",
                      systemImage: "rectangle.on.rectangle")
            } actions: {
                Button("New Slide …") { newSlide(by: nil) }
            }
        }
    }

    /// Everything the toolbar can do, also for the menu bar (with the same shortcuts there).
    private var actions: DeckActions {
        DeckActions(
            hasSlides: !deck.slides.isEmpty,
            hasTargetSlide: targetSlide != nil,
            canByUp: (selectedIndex ?? 0) > 0,
            canByBottom: selectedIndex.map { $0 < deck.slides.count - 1 } ?? false,
            inspectorOpen: inspectorOpen,
            themeIdentifier: deck.theme.identifier,
            export: { copySend = true },
            newSlide: { newSlide(by: targetSlide) },
            slideByUp: { if let id = selectedSlide { deck.advanceSlide(id, for: -1) } },
            slideByBottom: { if let id = selectedSlide { deck.advanceSlide(id, for: 1) } },
            slideDelete: deleteTargetSlide,
            elementGallery: { elementGallery = true },
            addA: select,
            mediumAdd: { showInspector(.media); mediaImport = true },
            selectTheme: { theme in
                if let fromLibrary = ThemeLibraryStorage.shared.library.theme(theme.identifier) { deck.theme = fromLibrary }
            },
            inspectorPart: inspectorPart,
            showInspector: { part in
                if inspectorOpen && inspectorPart == part { inspectorOpen = false } else { showInspector(part) }
            },
            present: startTalk,
            themesManage: { themesOpen = true })
    }

    private func startTalk() {
        openProblemsOnStart = Talk.openProblems(in: deck, findings: findings)
        if openProblemsOnStart > 0 { presentWarning = true } else { present() }
    }

    /// Deletes the target slide and then selects the neighboring one.
    private func deleteTargetSlide() {
        guard let id = targetSlide, let index = deck.slides.firstIndex(where: { $0.id == id }) else { return }
        deck.deleteSlide(id)
        let neighbor = deck.slides.indices.contains(index) ? deck.slides[index].id : deck.slides.last?.id
        selection = neighbor.map { .slide($0) }
    }

    /// Selected slide: Each one can have a background image (ADR 0015).
    private func showInspector(_ part: InspectorPart) {
        inspectorPart = part
        inspectorOpen = true
    }

    /// Inspector: notes, background or media – chosen via the buttons at the far right of the toolbar.
    private var inspector: some View {
        VStack(spacing: 0) {
            switch inspectorPart {
            case .findings:
                if findingsTotal {
                    FindingsOverviewView(overview: FindingsOverview(deck: deck, findings: findings.filter { !($0.concernsDeck && $0.rule == .contrast) }),
                                      currentSlide: selectedSlide) { id in
                        selection = .slide(id)
                        findingsTotal = false
                    }
                } else if let index = selectedIndex {
                    let id = deck.slides[index].id
                    FindingsPanel(slidesTitle: deck.slides[index].slideTitle ?? "",
                                 findings: findings.filter { $0.slideID == id },
                                 referenceErrors: referenceErrors.filter { $0.slideID == id },
                                 stepError: CodeSteps.error(in: deck.slides[index]),
                                 showOverview: { findingsTotal = true },
                                 showBackground: { showInspector(.background) })
                } else {
                    ContentUnavailableView("No slide selected", systemImage: "rectangle.dashed")
                }
            case .media:
                MediaRange(deck: $deck, importRequest: $mediaImport)
            case .notes, .background:
                if let index = selectedIndex {
                    if inspectorPart == .notes {
                        NotesEditor(notes: $deck.slides[index].notes, identifier: deck.slides[index].id)
                    } else {
                        // Format of the slide (ADR 0054); the background is its last group.
                        FormatRange(deck: deck, slide: $deck.slides[index],
                                      mediumAdd: { showInspector(.media); mediaImport = true })
                    }
                } else {
                    ContentUnavailableView("No slide selected", systemImage: "rectangle.dashed")
                }
            }
        }
    }

    private func setBackground(_ background: Background, `for` id: Slide.ID) {
        var new = background
        // The chosen presentation (fill or fit) is kept when the image changes.
        if let before = deck.slides.first(where: { $0.id == id })?.background, before.kind == .image {
            new.display = before.display
        }
        deck.setBackground(new, for: id)
        AccessibilityNotification.Announcement(String(localized: "Background image \(new.medium ?? "") set")).post()
    }

    /// Element from the gallery: insert directly or open the matching dialog.
    private func select(_ element: SlidesElement) {
        switch element {
        case .image: imageDialog = false
        case .imageWithCaption: imageDialog = true
        case .video: videoDialog = true
        case .table: tablesDialog = true
        case .codeBlock: codeBlockDialog = true
        case .callout: calloutDialog = true
        default: if let html = element.html(in: deck) { addA(html) }
        }
    }

    /// Inserts HTML at the slide's most recently set cursor position (at the end if there is no cursor),
    /// puts the cursor after it and shows the HTML field.
    private func addA(_ html: String) {
        guard let id = targetSlide, let slide = deck.slides.first(where: { $0.id == id }) else { return }
        let result = Insert.addA(html, in: slide.html, cursor: editor.cursor[id])
        editor.cursor[id] = result.cursor
        editor.request = .init(slideID: id, cursor: result.cursor)
        selection = .slide(id)
        deck.setHTML(result.html, for: id)
    }

    /// New slides are only created from a layout: opens the gallery.
    private func newSlide(by reference: Slide.ID?) {
        layoutsReference = reference
        layoutsGallery = true
    }

    /// Toolbar: on the left the slide, then content & design, then output, on the right the media.
    /// Shortcuts are in the menu bar (DeckBefehle) so that they are not bound twice.
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button("New Slide", systemImage: "plus.rectangle") {
                newSlide(by: targetSlide)
            }
            .help("New slide from a layout after the selected one (⌥⌘N)")
            .popover(isPresented: $layoutsGallery, arrowEdge: .bottom) {
                LayoutsGallery(deck: deck) { layout in
                    layoutsGallery = false
                    if layout.needsImage {
                        fullscreenDialog = true
                        return
                    }
                    selection = .slide(deck.newSlide(by: layoutsReference, layout: layout))
                }
            }
        }

        // Middle: everything for building, presenting and sharing.
        ToolbarItemGroup(placement: .principal) {
            Button("Insert", systemImage: "plus.square.on.square") {
                elementGallery = true
            }
            .disabled(targetSlide == nil)
            .help("Insert an element at the cursor: list, image, table, code block … (⌥⌘E, code block directly ⌥⌘K)")
            .popover(isPresented: $elementGallery, arrowEdge: .bottom) {
                ElementGallery(deck: deck) { element in
                    elementGallery = false
                    // Open dialogs only after the popover has closed.
                    DispatchQueue.main.async { select(element) }
                }
            }
            ThemeMenu(deck: $deck)
            Button("Present", systemImage: "play.fill") { startTalk() }
                .disabled(deck.slides.isEmpty)
                .help("Present from the selected slide (⌥⌘P)")
            Button("Share", systemImage: "square.and.arrow.up") { copySend = true }
                .disabled(deck.slides.isEmpty)
                .help("Save as HTML or PDF, or send via Mail, Messages, AirDrop")
        }

        // At the far right, as in Keynote: Each button shows its part in the inspector; clicking again hides it.
        ToolbarItemGroup(placement: .primaryAction) {
            ForEach(InspectorPart.allCases, id: \.self) { part in
                Toggle(isOn: Binding(get: { inspectorOpen && inspectorPart == part },
                                     set: { an in if an { showInspector(part) } else { inspectorOpen = false } })) {
                    if part == .findings { findingsButton } else { Label(part.name, systemImage: part.symbol) }
                }
                .toggleStyle(.button)
                .help(part.help)
            }
        }
    }

    /// "findings" button: accessibility symbol with a counter for the whole deck – red for violations, orange for
    /// "Hinweis" (ADR 0031, 0039). The counter is decoration only; for VoiceOver and as a tooltip the title names the level in words.
    private var findingsButton: some View {
        // From the cached findings: The button is drawn on every rebuild.
        let allFindings = findings
        let violations = Talk.openProblems(in: deck, findings: allFindings)
        let toCheck = Talk.toCheck(findings: allFindings)
        // A red badge with all findings, as is usual for counters; the title (and the tab) name the levels in words.
        let count = violations + toCheck
        let parts = [
            violations == 0 ? nil : (violations == 1 ? String(localized: "1 violation") : String(localized: "\(violations) violations")),
            toCheck == 0 ? nil : (toCheck == 1 ? String(localized: "1 notice") : String(localized: "\(toCheck) notices")),
        ].compactMap { $0 }
        let title = parts.isEmpty ? InspectorPart.findings.name : parts.joined(separator: ", ")
        return Label {
            Text(title)
        } icon: {
            Image(systemName: "text.page.badge.magnifyingglass")
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        Text("\(count)")
                            .font(.system(size: 9, weight: .bold)).monospacedDigit()
                            .foregroundStyle(.black)
                            .padding(.horizontal, 4)
                            .background(badgeRed, in: .capsule)
                    .overlay(Capsule().strokeBorder(.black.opacity(0.75), lineWidth: 1))
                            .offset(x: 8, y: -6)
                            .accessibilityHidden(true)
                    }
                }
        }
        .labelStyle(.iconOnly)
    }

    private func present() {
        let binding = $deck
        let start = deck.slides.firstIndex { $0.id == targetSlide }.map { $0 + 1 } ?? 1
        Presentation.start(deck: { binding.wrappedValue }, fromSlide: start)
    }

    /// Makes this deck reachable for the agent. It always reads and writes the current state,
    /// so that the user can keep working at the same time (ADR 0002, 0005).
    private func reportOnAgent() {
        guard agentWindow == nil else { return }
        let binding = $deck
        let selectionBinding = $selection
        let window = DeckWindow(
            read: { binding.wrappedValue },
            write: { binding.wrappedValue = $0 },
            selection: {
                if case .slide(let id) = selectionBinding.wrappedValue { id } else { nil }
            })
        let hintBinding = $agentHint
        window.activity = { text, changed in
            let hint = AgentHint(text: text, changed: changed)
            hintBinding.wrappedValue = hint
            if changed, UserDefaults.standard.object(forKey: Setting.agentMarker) as? Bool ?? true {
                AccessibilityNotification.Announcement(String(localized: "Claude: \(text)")).post()
            }
            // The note disappears shortly after the last activity.
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
                if hintBinding.wrappedValue?.id == hint.id { hintBinding.wrappedValue = nil }
            }
        }
        agentWindow = window
        MCPIntegration.shared.report(window)
        MCPIntegration.shared.activate(window.id)
    }
}

// MARK: - Sidebar

private struct Sidebar: View {
    @Binding var deck: Deck
    @Binding var selection: SidebarSelection?
    let targetSlide: Slide.ID?
    /// Opens the layouts gallery for a new slide after the given one.
    let newSlide: (Slide.ID?) -> Void
    let findings: [Finding]
    let referenceErrors: [ReferenceErrors]
    /// On opening, the slide list has focus: The selection appears in the accent color, and the arrow keys work immediately.
    @FocusState private var listFocused: Bool

    /// Deck findings that do not concern the Theme (e.g. language) – contrast is shown by the Theme notice bar.
    private var deckFindings: [Finding] { findings.filter { $0.concernsDeck && $0.rule != .contrast } }

    var body: some View {
        List(selection: $selection) {
            if !deckFindings.isEmpty {
                Section("Deck") {
                    ForEach(Array(deckFindings.enumerated()), id: \.offset) { _, finding in
                        Label(finding.message, systemImage: finding.step.symbol)
                            .foregroundStyle(finding.step == .violation ? Color.red : Color.orange)
                            .font(.callout)
                            .selectionDisabled()
                            .accessibilityLabel("Deck finding, \(finding.step.name), rule \(finding.rule.info.title): \(finding.message)")
                    }
                }
            }
            Section("Slides") {
                ForEach(Array(deck.slides.enumerated()), id: \.element.id) { index, slide in
                    SlidesLine(number: index + 1, slide: slide, deck: deck,
                                violations: findings.violations.filter { $0.slideID == slide.id }.count,
                                toCheck: findings.toCheck.filter { $0.slideID == slide.id }.count,
                                referenceErrorsCount: referenceErrors.filter { $0.slideID == slide.id }.count)
                        .tag(SidebarSelection.slide(slide.id))
                        .contextMenu {
                            Button("New Slide After …") { newSlide(slide.id) }
                            Divider()
                            Button("Move Up") { deck.advanceSlide(slide.id, for: -1) }
                                .disabled(index == 0)
                            Button("Move Down") { deck.advanceSlide(slide.id, for: 1) }
                                .disabled(index == deck.slides.count - 1)
                            Divider()
                            Button("Delete", role: .destructive) { deleteSlide(slide.id) }
                        }
                }
                .onMove { sources, target in deck.moveSlides(of: sources, by: target) }
            }
        }
        .focused($listFocused)
        .onAppear { DispatchQueue.main.async { listFocused = true } }
        .navigationTitle("Slides")
        .onDeleteCommand {
            if case .slide(let id) = selection { deleteSlide(id) }
        }
    }

    /// Deletes a slide and then selects the neighboring one.
    private func deleteSlide(_ id: Slide.ID) {
        guard let index = deck.slides.firstIndex(where: { $0.id == id }) else { return }
        deck.deleteSlide(id)
        if selection == .slide(id) {
            let neighbor = deck.slides.indices.contains(index) ? deck.slides[index].id : deck.slides.last?.id
            selection = neighbor.map { .slide($0) }
        }
    }
}

/// A slide in the sidebar: number and thumbnail as in Keynote, notices as badges.
private struct SlidesLine: View {
    let number: Int
    let slide: Slide
    let deck: Deck
    /// Proven violations (red) and findings "Hinweis" (orange) – separate, with their own symbol (ADR 0031).
    let violations: Int
    let toCheck: Int
    let referenceErrorsCount: Int

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Text("\(number)")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 18, alignment: .trailing)
            SlidesImage(html: SlidesDocumentCache.shared.html(for: slide, number: number, in: deck), media: deck.mediaForDisplay)
                .clipShape(.rect(cornerRadius: 4))
                .overlay {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(Color.secondary.opacity(0.35), lineWidth: 1)
                }
                .overlay(alignment: .bottomTrailing) { badge.padding(4) }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(linesLabel)
    }

    @ViewBuilder
    private var badge: some View {
        HStack(spacing: 4) {
            if referenceErrorsCount > 0 {
                Label("\(referenceErrorsCount)", systemImage: "photo.badge.exclamationmark")
                    .foregroundStyle(.black)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(badgeRed, in: .capsule)
                    .overlay(Capsule().strokeBorder(.black.opacity(0.75), lineWidth: 1))
            }
            if violations > 0 {
                Label("\(violations)", systemImage: Finding.Step.violation.symbol)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(badgeRed, in: .capsule)
                    .overlay(Capsule().strokeBorder(.black.opacity(0.75), lineWidth: 1))
            }
            if toCheck > 0 {
                Label("\(toCheck)", systemImage: Finding.Step.toCheck.symbol)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(badgeOrange, in: .capsule)
                    .overlay(Capsule().strokeBorder(.black.opacity(0.75), lineWidth: 1))
            }
        }
        .font(.caption2.weight(.semibold))
        .labelStyle(.titleAndIcon)
    }

    private var linesLabel: String {
        var label = String(localized: "Slide \(number): \(slide.slideTitle ?? String(localized: "without SlideTitle"))")
        if violations > 0 {
            label += ", " + (violations == 1 ? String(localized: "1 violation") : String(localized: "\(violations) violations"))
        }
        if toCheck > 0 {
            label += ", " + (toCheck == 1 ? String(localized: "1 notice") : String(localized: "\(toCheck) notices"))
        }
        if referenceErrorsCount > 0 {
            label += ", " + String(localized: "\(referenceErrorsCount) broken references")
        }
        return label
    }
}

// MARK: - Editing a slide

/// Parts of the inspector on the right.
enum InspectorPart: String, CaseIterable {
    case findings, notes, background, media

    var name: String {
        switch self {
        case .findings: String(localized: "Issues")
        case .notes: String(localized: "Notes")
        case .background: String(localized: "Format")
        case .media: String(localized: "Media")
        }
    }

    var symbol: String {
        switch self {
        case .findings: "text.page.badge.magnifyingglass"
        case .notes: "note.text"
        case .background: "paintbrush"
        case .media: "photo.on.rectangle.angled"
        }
    }

    var help: String {
        switch self {
        case .findings: String(localized: "Show or hide the findings of the slide on the right (⌥⌘1)")
        case .notes: String(localized: "Show or hide the speaker notes of the slide on the right (⌥⌘2)")
        case .background: String(localized: "Show or hide the slide format on the right (⌥⌘3)")
        case .media: String(localized: "Show or hide the media of the deck on the right (⌥⌘4)")
        }
    }

    var shortcut: KeyEquivalent {
        switch self {
        case .findings: "1"
        case .notes: "2"
        case .background: "3"
        case .media: "4"
        }
    }
}

private struct SlideEditing: View {
    let deck: Deck
    @Binding var slide: Slide
    let editor: EditorState
    let setBackground: (String) -> Void
    let mediumAdd: () -> Void
    @State private var previewTarget = false
    /// Step of the code highlighting in the preview; 0 = no highlighting.
    @State private var step = 0

    private var steps: [CodeSteps.Step] { CodeSteps.steps(in: slide) }

    var body: some View {
        VSplitView {
            VStack(spacing: 0) {
                // The bar keeps its place even without steps: Otherwise the preview shrinks when switching to a code slide
                // first and is only redrawn afterwards.
                stepBar
                    .opacity(steps.isEmpty ? 0 : 1)
                    .accessibilityHidden(steps.isEmpty)
                    .allowsHitTesting(!steps.isEmpty)
                    .disabled(steps.isEmpty)
                SlidePreview(html: SlidesScaffold.document(for: slide, in: deck, placeholder: true),
                              media: deck.mediaForDisplay,
                              highlighting: step >= 1 && step <= steps.count ? steps[step - 1] : nil)
                    .aspectRatio(CGFloat(SlidesScaffold.width) / CGFloat(SlidesScaffold.height),
                                 contentMode: .fit)
                    // Rounded corners, even edge and soft shadow so that a light slide stands out from the window
                    // (only in the editor, not while presenting).
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1).allowsHitTesting(false) }
                    .shadow(color: .black.opacity(0.14), radius: 10, y: 3)
                    .overlay {
                        if previewTarget {
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(Color.accentColor, lineWidth: 4)
                                .overlay {
                                    Label("Set as background image", systemImage: "photo.artframe")
                                        .padding(8)
                                        .background(.regularMaterial, in: .capsule)
                                }
                                .allowsHitTesting(false)
                        }
                    }
                    // Drag a medium from the media area onto the preview: background image of the slide.
                    .dropDestination(for: String.self) { contents, _ in
                        guard                               let name = contents.first.flatMap(Self.medium(from:)), deck.media[name] != nil else { return false }
                        setBackground(name)
                        return true
                    } isTargeted: { previewTarget = $0 }
                    .padding()
            }
            .frame(maxWidth: .infinity, minHeight: 180)

            // The HTML is always below the preview; notes and background are in the inspector.
            HTMLEditorField(text: $slide.html, identifier: slide.id, editor: editor)
                .clipShape(.rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
                .overlay(alignment: .topTrailing) {
                    // Indents the HTML according to its nesting – changes nothing else (ADR 0036).
                    Button("Indent HTML", systemImage: "increase.indent") { editor.indentRequest = slide.id }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .keyboardShortcut("i", modifiers: [.control, .command])
                        .help("Indent HTML (⌃⌘I)")
                        .padding(.top, 6)
                        .padding(.trailing, 18)
                }
                .padding()
            .frame(minHeight: 160)
        }
        .onChange(of: slide.id) { _, _ in step = 0 }
        .onChange(of: steps.count) { _, count in step = min(step, count) }
    }

    /// Click through the steps of the code highlighting; each step is announced for VoiceOver.
    private var stepBar: some View {
        HStack {
            Button("Previous Step", systemImage: "chevron.left") { go(to: step - 1) }
                .disabled(step == 0)
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
            Text(step == 0 ? "Code steps: \(steps.count)" : "Step \(step) of \(steps.count)")
                .monospacedDigit()
                .frame(minWidth: 150)
            Button("Next Step", systemImage: "chevron.right") { go(to: step + 1) }
                .disabled(step >= steps.count)
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
        }
        .labelStyle(.iconOnly)
        .padding(.top, 8)
        .help("Step through the code highlighting (⌥⌘← / ⌥⌘→)")
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Code steps")
    }

    private func go(to new: Int) {
        step = max(0, min(new, steps.count))
        let announcement = step == 0
            ? String(localized: "No highlighting")
            : String(localized: "Step \(step) of \(steps.count): \(CodeSteps.description(steps[step - 1].lines, language: AppLanguage.code))")
        AccessibilityNotification.Announcement(announcement).post()
    }
}

// MARK: - Agent activity

/// What the agent did last; never color alone: frame, text and announcement together.
struct AgentHint: Equatable {
    let id = UUID()
    let text: String
    let changed: Bool
}

/// Badge colors, fixed sRGB values so the system does not tint them differently in the sidebar list and in the panel. Black text on both stays above 4.5 : 1 (WCAG 1.4.3); white on this red would not.
let badgeRed = Color(.sRGB, red: 1.0, green: 0.22, blue: 0.24)
let badgeOrange = Color(.sRGB, red: 1.0, green: 0.62, blue: 0.0)

/// Blue of the window marker. Dark enough that white text in the pill reaches at least 4.5 : 1 (WCAG 1.4.3).
private let agentBlue = Color(red: 0.0, green: 0.31, blue: 0.80)

/// Colored frame around the window while the agent is working.
private struct AgentFrame: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .strokeBorder(agentBlue, lineWidth: 4)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Text for the activity, e.g. "Claude: Slide 3 changed".
private struct AgentPill: View {
    let hint: AgentHint

    var body: some View {
        Label("Claude: \(hint.text)", systemImage: "sparkles")
            .font(.callout.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(agentBlue, in: .capsule)
            .shadow(radius: 4, y: 2)
            .allowsHitTesting(false)
    }
}

extension SlideEditing {
    /// Medium from dragged image HTML (`<img src="media/…">`).
    static func medium(from html: String) -> String? {
        guard let hits = html.firstMatch(of: /src="(media\/[^"]+)"/) else { return nil }
        return ReferenceCheck.mediumName(from: htmlDecodedPublic(String(hits.1)))
    }

    private static func htmlDecodedPublic(_ text: String) -> String {
        text.replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&quot;", with: "\"")
    }
}

/// Veil over the window behind a dialog. It does not intercept clicks (the sheet blocks them anyway) and is invisible to VoiceOver.
private struct Dimming: View {
    let visible: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var littleMotion

    var body: some View {
        Color.black
            .opacity(visible ? (colorScheme == .dark ? 0.40 : 0.28) : 0)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .animation(littleMotion ? nil : .easeInOut(duration: 0.2), value: visible)
    }
}
