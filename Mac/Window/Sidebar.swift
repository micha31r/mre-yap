import AppKit
import SwiftUI


struct Sidebar: View {
    let model: AppModel

    @AppStorage("isSidebarCollapsed") private var isCollapsed = false

    var body: some View {
        VStack(alignment: isCollapsed ? .center : .leading, spacing: 4) {
            SidebarButton(title: isCollapsed ? "Expand sidebar" : "Collapse sidebar", isCollapsed: true) {
                Image(systemName: "sidebar.left")
            } action: {
                isCollapsed.toggle()
            }
            .frame(maxWidth: .infinity, alignment: isCollapsed ? .center : .trailing)
            .frame(height: topBarHeight)
            // Below the window's buttons when the sidebar is as narrow as they are.
            .padding(.top, isCollapsed ? topBarHeight - 8 : 0)

            SidebarButton(title: "Transcribe", isCollapsed: isCollapsed, isOpen: model.page == .transcribe) {
                Image(systemName: "mic")
            } action: {
                model.page = .transcribe
            }
            SidebarButton(title: "Instructions", isCollapsed: isCollapsed, isOpen: model.page == .instructions) {
                Image(systemName: "pencil.line")
            } action: {
                model.page = .instructions
            }

            Spacer()

            SidebarButton(
                title: "Usage",
                tooltip: usageSummary,
                isCollapsed: isCollapsed,
                isOpen: model.page == .usage
            ) {
                UsageRing(usage: model.accountStatus.usage)
                    .frame(width: 15, height: 15)
            } action: {
                model.page = .usage
            }
            AccountMenu(model: model, isCollapsed: isCollapsed)
        }
        .padding([.horizontal, .bottom], 8)
        .frame(width: isCollapsed ? 98 : 224)
        .background(Glass())
        .overlay(alignment: .trailing) {
            Color.line
                .frame(width: 1)
        }
    }

    private var usageSummary: String {
        guard let usage = model.accountStatus.usage else {
            return "Usage"
        }

        return usage.meters.map(\.summary).joined(separator: "\n")
    }
}


/// The blurred desktop behind the window.
private struct Glass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
    }
}


private struct SidebarButton<Icon: View>: View {
    let title: String
    var tooltip: String?
    let isCollapsed: Bool
    var isOpen = false
    @ViewBuilder let icon: Icon
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            SidebarLabel(title: title, isCollapsed: isCollapsed, isHighlighted: isOpen || isHovered) {
                icon
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(tooltip ?? (isCollapsed ? title : ""))
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }
}


private struct SidebarLabel<Icon: View>: View {
    let title: String
    let isCollapsed: Bool
    let isHighlighted: Bool
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 20)

            if !isCollapsed {
                Text(title)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, isCollapsed ? 0 : 10)
        .frame(width: isCollapsed ? 36 : nil, height: 36)
        .background(isHighlighted ? Color.ink.opacity(0.08) : .clear, in: .capsule)
        .contentShape(.capsule)
    }
}


private struct AccountMenu: View {
    let model: AppModel
    let isCollapsed: Bool

    @State private var isHovered = false

    // The menu opens above this view, while SwiftUI's own would open below the button.
    @State private var place = NSView()

    var body: some View {
        Button(action: open) {
            SidebarLabel(
                title: account?.maskedEmail ?? "Account",
                isCollapsed: isCollapsed,
                isHighlighted: model.page == .settings || isHovered
            ) {
                AccountAvatar(email: account?.email ?? "Account", size: 24)
            }
        }
        .buttonStyle(.plain)
        .background(MenuPlace(view: place))
        .onHover { isHovered = $0 }
        .accessibilityLabel("Account")
    }

    private var account: Account? {
        model.accountStatus.account
    }

    private func open() {
        let menu = NSMenu()
        menu.minimumWidth = place.bounds.width
        menu.addItem(title: "Settings", icon: "gearshape") {
            model.page = .settings
        }
        menu.addItem(title: "Log out", icon: "rectangle.portrait.and.arrow.right") {
            Task { await model.logOut() }
        }
        menu.popUp(positioning: nil, at: CGPoint(x: 0, y: place.bounds.maxY + 4 + menu.size.height), in: place)
    }
}


private struct MenuPlace: NSViewRepresentable {
    let view: NSView

    func makeNSView(context: Context) -> NSView {
        view
    }

    func updateNSView(_ view: NSView, context: Context) {
    }
}


private final class MenuAction: NSObject {
    private let run: () -> Void

    init(run: @escaping () -> Void) {
        self.run = run
    }

    @objc func select() {
        run()
    }
}


private extension NSMenu {
    func addItem(title: String, icon: String, run: @escaping () -> Void) {
        let action = MenuAction(run: run)
        let item = NSMenuItem(title: title, action: #selector(MenuAction.select), keyEquivalent: "")
        item.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
        item.target = action

        // The target alone would not keep the action.
        item.representedObject = action
        addItem(item)
    }
}
