import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The window: the slots in a glass column at one side, the clipboard in a
/// glass column at the other, and between them the page, with its verbs at
/// the head and a status line at the foot. The window has no title bar of its own — the columns
/// run up under the traffic lights.
struct ContentView: View {
    let store: SlotStore
    let controller: EditorController
    let clipboard: ClipboardPeek
    @Environment(\.colorScheme) private var scheme
    @AppStorage(AppearanceSetting.key) private var appearanceRaw = AppearanceSetting.system.rawValue
    @AppStorage(Preferences.labelsKey) private var showsLabels = true
    @AppStorage(Preferences.clipboardKey) private var showsClipboard = true
    @AppStorage(Preferences.slotsWidthKey) private var slotsWidth = 184.0
    @AppStorage(Preferences.clipboardWidthKey) private var clipboardWidth = 224.0

    /// Room for the traffic lights over the slots.
    private static let lightsRoom: CGFloat = 34

    var body: some View {
        let theme = Theme.of(scheme)
        let hue = Theme.hue(store.selected)
        // One sheet of glass under the whole window, with a breath of the
        // slot's colour in it; the page lies on it as the top of a pile, the
        // slots and the clipboard on the glass itself.
        HStack(spacing: 0) {
            tabs(theme)
                .frame(width: slotsWidth)

            ColumnGrip(width: $slotsWidth, range: 120...340, grows: .trailing)

            page(theme, hue)
                .frame(minWidth: 380)
                .padding(.top, 16)
                .padding(.bottom, 10)
                .padding(.trailing, showsClipboard ? 0 : 10)

            if showsClipboard {
                ColumnGrip(width: $clipboardWidth, range: 160...460, grows: .leading)
                ClipboardColumn(clipboard: clipboard, theme: theme)
                    .frame(width: clipboardWidth)
            }
        }
        .frame(minHeight: 400)
        .background {
            ZStack {
                GlassBacking()
                theme.veil
                LinearGradient(colors: [hue.opacity(theme.isDark ? 0.15 : 0.17), hue.opacity(0.04)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .animation(.easeOut(duration: 0.25), value: store.selected)
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea(.container, edges: .top)
        .onAppear {
            controller.focus()
            clipboard.start()
        }
    }

    // MARK: - The page

    /// The slot's sheet, with the edges of two more behind it.
    private func page(_ theme: Theme, _ hue: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return VStack(spacing: 0) {
            verbs(theme, hue)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture()))

            EditorView(controller: controller, slot: store.selected)
                // No rule between the bar and the text: what scrolls under
                // the bar fades out instead.
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 8)
                        Rectangle()
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 8)
                    }
                }
                .overlay { if !store.isFilled(store.selected) { blank(theme, hue) } }

            HStack(spacing: 7) {
                Circle().fill(store.isFilled(store.selected) ? hue : theme.ink.opacity(0.2)).frame(width: 6, height: 6)
                Text(status)
                Spacer()
                appearanceSwitch(theme)
            }
            .font(.system(size: 11))
            .foregroundStyle(theme.ink.opacity(0.5))
            .padding(.leading, 20)
            .padding(.trailing, 10)
            .padding(.top, 4)
            .padding(.bottom, 9)
        }
        .background {
            ZStack(alignment: .top) {
                theme.page
                LinearGradient(colors: [hue.opacity(theme.isDark ? 0.13 : 0.09), hue.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 150)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(theme.stroke, lineWidth: 1))
        .background(alignment: .top) {
            ZStack(alignment: .top) {
                sheet(theme, inset: 24, up: 9, strength: 0.4)
                sheet(theme, inset: 12, up: 4.5, strength: 0.7)
                shape.fill(theme.page).shadow(color: .black.opacity(theme.isDark ? 0.35 : 0.13), radius: 9, y: 3)
            }
        }
    }

    private func sheet(_ theme: Theme, inset: CGFloat, up: CGFloat, strength: Double) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: 12, topTrailingRadius: 12, style: .continuous)
            .fill(theme.pile.opacity(strength))
            .overlay(UnevenRoundedRectangle(topLeadingRadius: 12, topTrailingRadius: 12, style: .continuous)
                .strokeBorder(theme.stroke, lineWidth: 1))
            .frame(height: 40)
            .padding(.horizontal, inset)
            .offset(y: -up)
    }

    /// What an empty slot says of itself; a click goes through to the text.
    private func blank(_ theme: Theme, _ hue: Color) -> some View {
        VStack(spacing: 6) {
            Text(verbatim: "\(store.selected + 1)")
                .font(.system(size: 92, weight: .thin, design: .rounded))
                .foregroundStyle(hue.opacity(theme.isDark ? 0.75 : 0.6))
            Text("Type here, or ⌘V to paste")
                .font(.system(size: 12))
                .foregroundStyle(theme.ink.opacity(0.4))
        }
        .padding(.bottom, 24)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var status: String {
        let count = store.lengths[store.selected]
        let slot = "Slot \(store.selected + 1)"
        if count == 0 { return "\(slot) · empty" }
        return "\(slot) · " + (count == 1 ? "1 character" : "\(count.formatted()) characters")
    }

    // MARK: - The slots

    /// The slots, top to bottom: a filled one wears its number in its colour
    /// and shows its first line, the chosen one stands on a plate.
    private func tabs(_ theme: Theme) -> some View {
        VStack(spacing: 2) {
            Color.clear.frame(height: Self.lightsRoom).contentShape(Rectangle()).gesture(WindowDragGesture())
            ForEach(0..<SlotStore.count, id: \.self) { index in
                SlotRow(index: index, chosen: index == store.selected, filled: store.isFilled(index),
                        hasWords: store.hasWords[index], preview: store.previews[index], theme: theme,
                        verb: { verb in on(index, verb) }) {
                    store.selected = index
                    controller.focus()
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
    }

    /// A verb from a slot's own menu: the slot is put on the page first —
    /// a verb acts on what is seen — and then it is done.
    private func on(_ index: Int, _ verb: SlotVerb) {
        let wasShown = store.selected == index
        store.selected = index
        controller.show(index)
        switch verb {
        case .paste, .pastePlain: controller.aim(atEnd: !wasShown)
        case .copy, .copyPlain: controller.aim(atEnd: false)
        case .save, .clear: break
        }
        switch verb {
        case .paste: controller.paste()
        case .pastePlain: controller.pastePlain()
        case .copy: controller.copy() as Void   // not NSObject's copy()
        case .copyPlain: controller.copyPlain()
        case .save: controller.save()
        case .clear: controller.clear()
        }
    }

    // MARK: - The verbs

    /// With their names where they are wanted and there is room for them.
    private func verbs(_ theme: Theme, _ hue: Color) -> some View {
        ViewThatFits(in: .horizontal) {
            if showsLabels { verbs(theme, hue, named: true) }
            verbs(theme, hue, named: false)
        }
    }

    private func verbs(_ theme: Theme, _ hue: Color, named: Bool) -> some View {
        let empty = !store.isFilled(store.selected)
        let wordless = !store.hasWords[store.selected]
        return HStack(spacing: 7) {
            VerbGroup(theme: theme) {
                // In an empty slot this is what one has come for.
                verb("doc.on.clipboard", "Paste", "Paste — ⌘V", theme, named, lit: empty ? hue : nil) { controller.paste() }
                verb("text.badge.plus", "Plain", "Paste as Plain Text — ⌥⇧⌘V", theme, named) { controller.pastePlain() }
            }
            VerbGroup(theme: theme) {
                verb("doc.on.doc", "Copy", "Copy the selection, or the whole slot — ⇧⌘C", theme, named, off: empty) { controller.copy() }
                verb("text.alignleft", "Plain", "Copy as Plain Text — ⌥⇧⌘C", theme, named, off: wordless) { controller.copyPlain() }
            }
            Spacer(minLength: 0)
            VerbGroup(theme: theme) {
                verb("square.and.arrow.down", "Save", "Save to File… — ⌘S", theme, named, off: empty) { controller.save() }
            }
            VerbGroup(theme: theme) {
                verb("trash", "Clear", "Clear Slot — ⇧⌘⌫", theme, named, off: empty) { controller.clear() }
            }
        }
    }

    private func verb(_ symbol: String, _ label: String, _ help: String, _ theme: Theme, _ named: Bool,
                      lit: Color? = nil, off: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 16)
                if named {
                    Text(label)
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .padding(.horizontal, named ? 7 : 8)
            .frame(height: 26)
            .contentShape(Capsule())
        }
        .buttonStyle(VerbStyle(theme: theme, lit: lit))
        .disabled(off)
        .help(help)
        .accessibilityLabel(help.components(separatedBy: " — ")[0])
    }

    /// Auto · Day · Night, in the status line.
    private func appearanceSwitch(_ theme: Theme) -> some View {
        HStack(spacing: 1) {
            ForEach(AppearanceSetting.allCases, id: \.rawValue) { setting in
                let chosen = setting.rawValue == appearanceRaw
                Button {
                    appearanceRaw = setting.rawValue
                    setting.apply()
                } label: {
                    Image(systemName: setting.symbol)
                        .font(.system(size: 10, weight: chosen ? .semibold : .regular))
                        .frame(width: 26, height: 18)
                        .foregroundStyle(theme.ink.opacity(chosen ? 0.9 : 0.45))
                        .background(Capsule().fill(theme.ink.opacity(chosen ? 0.12 : 0)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(setting.title)
            }
        }
        .padding(2)
        .background(Capsule().fill(theme.ink.opacity(0.06)))
    }
}

/// What the user can switch off; the menus and the window read the same keys.
enum Preferences {
    static let labelsKey = "showsButtonLabels"
    static let clipboardKey = "showsClipboard"
    static let slotsWidthKey = "slotsWidth"
    static let clipboardWidthKey = "clipboardWidth"
}

/// The gap between a side column and the page: drag it to size the column.
/// A double click puts the width back.
private struct ColumnGrip: View {
    enum Side { case leading, trailing }
    @Binding var width: Double
    let range: ClosedRange<Double>
    /// The side the column grows toward as the grip moves.
    let grows: Side
    @State private var start: Double?
    @State private var hovered = false

    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(hovered || start != nil ? 0.10 : 0))
            .frame(width: 3)
            .frame(maxHeight: .infinity)
            .padding(.horizontal, 3)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
            .pointerStyle(.columnResize)
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { drag in
                        let from = start ?? width
                        start = from
                        let moved = grows == .trailing ? drag.translation.width : -drag.translation.width
                        width = min(max(from + moved, range.lowerBound), range.upperBound)
                    }
                    .onEnded { _ in start = nil }
            )
            .onTapGesture(count: 2) { width = grows == .trailing ? 184 : 224 }
    }
}

/// What the bar's buttons do — the same six in a slot's menu.
enum SlotVerb { case paste, pastePlain, copy, copyPlain, save, clear }

/// One slot in the column.
private struct SlotRow: View {
    let index: Int
    let chosen: Bool
    let filled: Bool
    let hasWords: Bool
    let preview: String
    let theme: Theme
    let verb: (SlotVerb) -> Void
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        let hue = Theme.hue(index)
        let badge = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let plate = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Button(action: action) {
            HStack(spacing: 9) {
                Text(index == 9 ? "0" : "\(index + 1)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .frame(width: 22, height: 20)
                    .foregroundStyle(filled ? .white : theme.ink.opacity(chosen ? 0.75 : 0.4))
                    .background {
                        if filled {
                            badge.fill(hue.gradient)
                        } else {
                            badge.strokeBorder(theme.ink.opacity(chosen ? 0.3 : 0.14), lineWidth: 1)
                        }
                    }
                // Ten times «Empty» is noise: an empty slot says it only when
                // it is asked.
                Text(filled ? preview : chosen || hovered ? "Empty" : "")
                    .font(.system(size: 12, weight: chosen && filled ? .medium : .regular))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .foregroundStyle(theme.ink.opacity(filled ? (chosen ? 0.95 : 0.75) : 0.4))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7)
            .frame(height: 33)
            .background {
                if chosen {
                    plate.fill(hue.opacity(theme.isDark ? 0.26 : 0.17))
                        .overlay(plate.strokeBorder(hue.opacity(theme.isDark ? 0.45 : 0.35), lineWidth: 1))
                } else if hovered {
                    plate.fill(theme.ink.opacity(0.06))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help("Slot \(index + 1) — ⌘\(index == 9 ? 0 : index + 1)")
        .accessibilityLabel("Slot \(index + 1), \(filled ? preview : "empty")")
        .accessibilityAddTraits(chosen ? .isSelected : [])
        // Everything the bar does, for this slot, under the right button.
        .contextMenu {
            Button("Paste", systemImage: "doc.on.clipboard") { verb(.paste) }
            Button("Paste as Plain Text", systemImage: "text.badge.plus") { verb(.pastePlain) }
            Divider()
            Button("Copy", systemImage: "doc.on.doc") { verb(.copy) }.disabled(!filled)
            Button("Copy as Plain Text", systemImage: "text.alignleft") { verb(.copyPlain) }.disabled(!hasWords)
            Divider()
            Button("Save to File…", systemImage: "square.and.arrow.down") { verb(.save) }.disabled(!filled)
            Divider()
            Button("Clear", systemImage: "trash") { verb(.clear) }.disabled(!filled)
        }
    }
}

/// The clipboard as it stands: a look, nothing to edit.
private struct ClipboardColumn: View {
    let clipboard: ClipboardPeek
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .medium))
                    .frame(width: 16)
                Text("Clipboard").font(.system(size: 12, weight: .semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(theme.ink.opacity(0.65))
            // On the line of the page's verbs.
            .frame(height: 26)
            .padding(.top, 28)
            .contentShape(Rectangle())
            .gesture(WindowDragGesture())
            content
            Spacer(minLength: 0)
        }
        .padding(.leading, 8)
        .padding(.trailing, 14)
        .padding(.bottom, 12)
    }

    private var symbol: String {
        switch clipboard.content {
        case .empty, .other: return "clipboard"
        case .concealed: return "lock"
        case .text: return "text.alignleft"
        case .image, .mixed: return "photo"
        case .files: return "doc"
        case .withheld: return "hand.raised"
        }
    }

    @ViewBuilder private var content: some View {
        switch clipboard.content {
        case .empty:
            card { note("Empty") }
        case .concealed:
            card { note("Concealed", "A password manager marked it; it is not read.") }
        case .other:
            card { note("Not text or a picture") }
        case .text(let head, let characters):
            card { words(head) }
            caption(characters == 1 ? "1 character" : "\(characters.formatted()) characters")
        case .image(let image, let width, let height):
            picture(image)
            caption(width > 0 ? "\(width) × \(height)" : "Picture")
        case .mixed(let head, let characters, let pictures):
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 8) {
                    if !head.isEmpty { card { words(head).lineLimit(8) } }
                    ForEach(Array(pictures.enumerated()), id: \.offset) { _, image in picture(image) }
                    caption((characters == 1 ? "1 character" : "\(characters.formatted()) characters")
                            + " · " + (pictures.count == 1 ? "1 picture" : "\(pictures.count) pictures"))
                }
            }
        case .files(let names):
            card {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(names.prefix(12).enumerated()), id: \.offset) { _, name in
                        HStack(spacing: 6) {
                            Image(nsImage: NSWorkspace.shared.icon(for: UTType(filenameExtension: (name as NSString).pathExtension) ?? .data))
                                .resizable()
                                .frame(width: 16, height: 16)
                            Text(name).font(.system(size: 11)).lineLimit(1).truncationMode(.middle)
                                .foregroundStyle(theme.ink.opacity(0.8))
                        }
                    }
                }
            }
            caption(names.count == 1 ? "1 file" : "\(names.count) files")
        case .withheld(let kind):
            card {
                VStack(alignment: .leading, spacing: 8) {
                    note(kind, "macOS asks before this app reads the clipboard. Allow it once in Settings to see the preview.")
                    Button("Clipboard Privacy Settings…") { NSWorkspace.shared.open(ClipboardPeek.privacySettings) }
                        .buttonStyle(.link)
                        .font(.system(size: 11))
                }
            }
        }
    }

    private func card(@ViewBuilder _ inside: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return inside()
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(theme.page.opacity(theme.isDark ? 0.55 : 0.7)))
            .overlay(shape.strokeBorder(theme.stroke, lineWidth: 1))
    }

    private func words(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(theme.ink.opacity(0.8))
            .lineSpacing(2)
    }

    private func picture(_ image: NSImage) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return Image(nsImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .clipShape(shape)
            .overlay(shape.strokeBorder(theme.stroke, lineWidth: 1))
            .shadow(color: .black.opacity(theme.isDark ? 0.3 : 0.12), radius: 6, y: 2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.system(size: 10.5)).foregroundStyle(theme.ink.opacity(0.45)).padding(.leading, 2)
    }

    private func note(_ title: String, _ detail: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.ink.opacity(0.55))
            if let detail {
                Text(detail).font(.system(size: 11)).foregroundStyle(theme.ink.opacity(0.4))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The system's sidebar glass: what is behind the window shows through.
private struct GlassBacking: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// Verbs that belong together, in one capsule.
private struct VerbGroup<Content: View>: View {
    let theme: Theme
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 0) { content }
            .padding(2)
            .background(Capsule(style: .circular).fill(theme.ink.opacity(theme.isDark ? 0.07 : 0.05)))
            .overlay(Capsule(style: .circular).strokeBorder(theme.ink.opacity(0.06), lineWidth: 1))
    }
}

/// A verb that answers the pointer and the press; a lit one stands out.
private struct VerbStyle: ButtonStyle {
    let theme: Theme
    let lit: Color?
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(lit == nil ? theme.ink.opacity(enabled ? 0.8 : 0.25) : .white)
            .background {
                if let lit { Capsule().fill(lit.gradient) }
                Capsule().fill(theme.ink.opacity(configuration.isPressed ? 0.16 : hovered && enabled ? 0.08 : 0))
            }
            .onHover { hovered = $0 }
    }
}
