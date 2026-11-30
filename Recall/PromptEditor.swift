import SwiftUI

struct PromptEditor: View {
    @Bindable var prompt: Prompt
    @Environment(PromptStore.self) private var store
    @FocusState private var focus: Field?

    private enum Field {
        case title
        case body
    }

    private static let readingWidth: CGFloat = 680
    private static let textInset: CGFloat = 5

    var body: some View {
        GeometryReader { proxy in
            let side = max(32, (proxy.size.width - Self.readingWidth) / 2)

            Group {
                if let version = comparedVersion {
                    VersionDiffView(prompt: prompt, version: version, horizontalInset: side)
                } else {
                    editor(side: side)
                }
            }
            .padding(.top, 22)
        }
        .overlay(alignment: .bottom) {
            Group {
                if store.isImproving(prompt) {
                    ImprovingCapsule(prompt: prompt)
                } else if comparedVersion == nil {
                    CopyCapsule(prompt: prompt)
                }
            }
            .padding(.bottom, 26)
            .transition(.blurReplace)
        }
        .animation(.smooth, value: store.isImproving(prompt))
        .inspector(isPresented: historyBinding) {
            HistoryInspector(prompt: prompt)
        }
        .toolbar { toolbar }
        .onAppear(perform: focusTitleIfRequested)
        .onChange(of: store.titleFocusRequest) { focusTitleIfRequested() }
        .onChange(of: focus) { _, newValue in
            store.isEditorFocused = newValue != nil
        }
        .onDisappear {
            store.isEditorFocused = false
        }
    }

    private var comparedVersion: PromptVersion? {
        guard store.isHistoryVisible,
              let version = store.version(with: store.selectedVersionID),
              version.prompt?.uuid == prompt.uuid,
              !(version.matches(prompt) && store.versions(of: prompt).first?.uuid == version.uuid)
        else { return nil }
        return version
    }

    private var historyBinding: Binding<Bool> {
        Binding {
            store.isHistoryVisible
        } set: { newValue in
            if newValue != store.isHistoryVisible { store.toggleHistory() }
        }
    }

    private func editor(side: CGFloat) -> some View {
        let improving = store.isImproving(prompt)
        return VStack(alignment: .leading, spacing: 14) {
            header
                .padding(.horizontal, side + Self.textInset)
                .disabled(improving)

            TextEditor(text: text)
                .font(.system(size: 19, design: .serif))
                .lineSpacing(7)
                .scrollContentBackground(.hidden)
                .safeAreaPadding(.bottom, 96)
                .focused($focus, equals: .body)
                .overlay(alignment: .topLeading) {
                    if prompt.text.isEmpty {
                        Text("Write the prompt you want to keep…")
                            .font(.system(size: 19, design: .serif))
                            .foregroundStyle(.tertiary)
                            .padding(.leading, Self.textInset)
                            .allowsHitTesting(false)
                    }
                }
                .padding(.horizontal, side)
                .id(store.editorRevision)
                .disabled(improving)
                .opacity(improving ? 0.45 : 1)
                .animation(.smooth, value: improving)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            TextField("Title", text: title, prompt: Text("Untitled"))
                .textFieldStyle(.plain)
                .font(.headline)
                .foregroundStyle(.secondary)
                .focused($focus, equals: .title)
                .onSubmit { focus = .body }

            Text(metadata)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .help("Edited \(prompt.updatedAt.formatted(date: .abbreviated, time: .shortened))")
        }
    }

    private var metadata: String {
        let words = prompt.wordCount.formatted()
        let tokens = prompt.estimatedTokens.formatted()
        return String(localized: "\(words) words · ≈\(tokens) tokens")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        NewPromptToolbarItem()

        ToolbarSpacer(.flexible)

        ToolbarItem {
            Button("Improve with Claude", systemImage: "sparkles") {
                store.improve(prompt)
            }
            .disabled(!store.canImprove(prompt))
            .help("Improve with Claude (⇧⌘I)")
        }

        ToolbarSpacer(.fixed)

        ToolbarItemGroup {
            Button {
                store.toggleFavorite(prompt)
            } label: {
                Label(
                    prompt.isFavorite ? "Remove from Favorites" : "Add to Favorites",
                    systemImage: prompt.isFavorite ? "star.fill" : "star"
                )
                .foregroundStyle(prompt.isFavorite ? AnyShapeStyle(.yellow) : AnyShapeStyle(.primary))
                .contentTransition(.symbolEffect(.replace))
            }
            .help(prompt.isFavorite ? "Remove from Favorites (⌘D)" : "Add to Favorites (⌘D)")

            Button("Delete", systemImage: "trash") {
                store.delete(prompt)
            }
            .help("Delete Prompt (⌘⌫)")

            Button("History", systemImage: "clock.arrow.trianglehead.counterclockwise.rotate.90") {
                store.toggleHistory()
            }
            .help(store.isHistoryVisible ? "Hide Version History (⌘Y)" : "Show Version History (⌘Y)")
        }
    }

    private var title: Binding<String> {
        Binding {
            prompt.title
        } set: { newValue in
            guard newValue != prompt.title else { return }
            prompt.title = newValue
            store.recordEdit(prompt)
        }
    }

    private var text: Binding<String> {
        Binding {
            prompt.text
        } set: { newValue in
            guard newValue != prompt.text else { return }
            prompt.text = newValue
            store.recordEdit(prompt)
        }
    }

    private func focusTitleIfRequested() {
        guard store.pendingTitleFocus == prompt.uuid else { return }
        store.pendingTitleFocus = nil
        Task { focus = .title }
    }
}

private struct CopyCapsule: View {
    let prompt: Prompt
    @Environment(PromptStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let copied = store.didJustCopy(prompt)

        Button {
            store.copy(prompt)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .fontWeight(.semibold)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: store.copyCount)
                Text(copied ? "Copied" : "Copy Prompt")
                    .contentTransition(.opacity)
                if !copied {
                    Text(verbatim: "⇧⌘C")
                        .opacity(0.6)
                        .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                }
            }
            .font(.body.weight(.medium))
            .padding(.horizontal, 6)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.extraLarge)
        .tint(copied ? Color.green.mix(with: .black, by: 0.22) : nil)
        .disabled(!prompt.canCopy)
        .help("Copy Prompt (⇧⌘C)")
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.32), value: copied)
    }
}

private struct ImprovingCapsule: View {
    let prompt: Prompt
    @Environment(PromptStore.self) private var store

    var body: some View {
        HStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)
            Text("Improving with Claude…")
                .font(.body.weight(.medium))
            Button("Cancel") {
                store.cancelImprove(prompt)
            }
            .buttonStyle(.glass)
            .controlSize(.small)
            .keyboardShortcut(.cancelAction)
        }
        .padding(.leading, 18)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .contain)
    }
}
