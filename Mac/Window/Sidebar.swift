import AppKit
import SwiftUI


struct Sidebar: View {
    let model: AppModel

    @AppStorage("isSidebarCollapsed") private var isCollapsed = false

    var body: some View {
        VStack(alignment: isCollapsed ? .center : .leading, spacing: 4) {
            HStack(spacing: 8) {
                if !isCollapsed {
                    Orb()
                        .frame(width: 20)
                    Text("Yap")
                        .font(.title3.weight(.semibold))
                    Spacer()
                }

                SidebarButton(title: isCollapsed ? "Expand sidebar" : "Collapse sidebar", isCollapsed: true) {
                    Image(systemName: "sidebar.left")
                } action: {
                    isCollapsed.toggle()
                }
            }
            // Beside the window's buttons, or below them when the sidebar is as narrow as they are.
            .padding(.leading, isCollapsed ? 0 : 84)
            .frame(height: topBarHeight)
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

            SidebarButton(title: "Usage", isCollapsed: isCollapsed, isOpen: model.page == .usage) {
                UsageRing(usage: model.accountStatus.usage)
                    .frame(width: 15, height: 15)
            } action: {
                model.page = .usage
            }
            .help(usageSummary)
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
        .help(isCollapsed ? title : "")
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

    var body: some View {
        Menu {
            Button("Settings", systemImage: "gearshape") {
                model.page = .settings
            }
            Button("Log out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                Task { await model.logOut() }
            }
        } label: {
            SidebarLabel(title: email, isCollapsed: isCollapsed, isHighlighted: model.page == .settings || isHovered) {
                Text(email.prefix(1).uppercased())
                    .font(.caption.weight(.semibold))
                    .frame(width: 24, height: 24)
                    .background(Color.ink.opacity(0.12), in: .circle)
            }
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .onHover { isHovered = $0 }
        .accessibilityLabel("Account")
    }

    private var email: String {
        model.accountStatus.account?.email ?? "Account"
    }
}
