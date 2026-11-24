import SwiftUI

/// UX lab: Search as a field centred in the window's title bar (as Ari), not an icon among the others. It opens the
/// same Search sheet as ⌘F, which it shows as its hint.
struct MacTitleBarSearch: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(Amb.mutedForeground)
                Text("Search or jump to…").foregroundStyle(Amb.mutedForeground)
                Spacer(minLength: 8)
                HStack(spacing: 3) { Keycap(text: "⌘"); Keycap(text: "K") }
            }
            .font(.amb(.footnote))
            .padding(.horizontal, 10)
            .frame(width: 360, height: 28)
            .background(Amb.background, in: RoundedRectangle(cornerRadius: Amb.radiusControl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Amb.radiusControl, style: .continuous).stroke(Amb.border))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Search").accessibilityIdentifier("search")
    }
}

/// Puts `MacTitleBarSearch` in the middle of the window's title bar, once per window. SwiftUI's `.principal` and
/// `.navigation` toolbar items (and a toolbar search field) never reach this window's toolbar, so the field is an
/// AppKit hosting view centred in the title bar, under the same theme and text size.
struct MacTitleBarSearchInstaller: NSViewRepresentable {
    let action: () -> Void

    func makeNSView(context: Context) -> NSView { Probe(action: action) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class Probe: NSView {
        let action: () -> Void
        init(action: @escaping () -> Void) { self.action = action; super.init(frame: .zero) }
        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // The title bar's container, above the toolbar view: the toolbar's title area spans the whole bar and
            // would otherwise take the click.
            guard let window, let titlebar = window.standardWindowButton(.closeButton)?.superview?.superview,
                  !titlebar.subviews.contains(where: { $0.identifier == Self.id }) else { return }
            let host = ClickableHost(rootView: AnyView(MacTitleBarSearch(action: action).appTextSize()))
            host.identifier = Self.id
            host.translatesAutoresizingMaskIntoConstraints = false
            titlebar.addSubview(host, positioned: .above, relativeTo: nil)
            NSLayoutConstraint.activate([
                host.centerXAnchor.constraint(equalTo: titlebar.centerXAnchor),
                host.centerYAnchor.constraint(equalTo: titlebar.centerYAnchor),
            ])
            // UX lab: in full screen macOS moves the title bar into its own window and paints it opaque white, so the
            // content panel's top gap disappeared into it. The frame colour sits behind the title bar, and the system's
            // backgrounds there are switched off whenever the window enters full screen.
            // Inside the title bar view itself (the close button's parent), at the back: its container spans the whole
            // window outside full screen, which covered the content.
            if let bar = window.standardWindowButton(.closeButton)?.superview {
                let backdrop = FrameBackdrop()
                backdrop.isHidden = true   // full screen only; outside it this view spans the whole window
                backdrop.translatesAutoresizingMaskIntoConstraints = false
                bar.addSubview(backdrop, positioned: .below, relativeTo: nil)
                NSLayoutConstraint.activate([
                    backdrop.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
                    backdrop.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
                    backdrop.topAnchor.constraint(equalTo: bar.topAnchor),
                    backdrop.bottomAnchor.constraint(equalTo: bar.bottomAnchor),
                ])
            }
            for name in [NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
                NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak titlebar] note in
                    let full = (note.object as? NSWindow)?.styleMask.contains(.fullScreen) ?? false
                    MainActor.assumeIsolated { if let titlebar { Self.systemBackgrounds(in: titlebar, hidden: full) } }
                }
            }
            // Lab flag (sample app only): `-UXFullScreen YES` enters full screen at launch, for captures.
            if FixtureEnvironment.requested, UserDefaults.standard.bool(forKey: "UXFullScreen"), !window.styleMask.contains(.fullScreen) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak window] in window?.toggleFullScreen(nil) }
            }
            // A window restored straight into full screen never posts "did enter".
            if window.styleMask.contains(.fullScreen) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak titlebar] in
                    if let titlebar { Self.systemBackgrounds(in: titlebar, hidden: true) }
                }
            }
        }

        /// In full screen: the title bar's own material views (opaque there) off, the frame-coloured backdrop on.
        static func systemBackgrounds(in view: NSView, hidden: Bool) {
            for subview in view.subviews {
                if subview is NSVisualEffectView { subview.isHidden = hidden }
                if subview is FrameBackdrop { subview.isHidden = !hidden }
                systemBackgrounds(in: subview, hidden: hidden)
            }
        }

        static let id = NSUserInterfaceItemIdentifier("ux.titlebar.search")
    }

    /// Paints the window frame's colour (`Amb.sidebar`), following light and dark.
    private final class FrameBackdrop: NSView {
        override func draw(_ dirtyRect: NSRect) {
            NSColor(Amb.sidebar).setFill()
            dirtyRect.fill()
        }
        override func viewDidChangeEffectiveAppearance() { needsDisplay = true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    /// The title bar treats a press as the start of a window drag; this host keeps presses for its button, and takes
    /// the first click even when the window isn't key.
    private final class ClickableHost: NSHostingView<AnyView> {
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }
}

/// One key of a shortcut, drawn as a small keycap (as Ari's ⌘ K).
struct Keycap: View {
    let text: String
    var body: some View {
        Text(text).font(.amb(.caption2).weight(.medium)).foregroundStyle(Amb.mutedForeground)
            .frame(minWidth: 18, minHeight: 18)
            .background(Amb.background, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(Amb.border))
    }
}
