import AppKit
import SwiftUI


struct Sidebar: View {
    let model: AppModel
    @Binding var page: Page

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
            .padding(.leading, isCollapsed ? 0 : 10)
            .padding(.bottom, 12)

            SidebarButton(title: "Transcribe", isCollapsed: isCollapsed, isOpen: page == .transcribe) {
                Image(systemName: "mic")
            } action: {
                page = .transcribe
            }
            SidebarButton(title: "Instructions", isCollapsed: isCollapsed, isOpen: page == .instructions) {
                Image(systemName: "pencil.line")
            } action: {
                page = .instructions
            }

            Spacer()

            SidebarButton(title: "Usage", isCollapsed: isCollapsed, isOpen: page == .usage) {
                UsageRing(usage: model.accountStatus.usage)
                    .frame(width: 15, height: 15)
            } action: {
                page = .usage
            }
            .help(usageSummary)
            AccountMenu(model: model, isCollapsed: isCollapsed, page: $page)
        }
        // The window's buttons are above, and the collapsed sidebar is as wide as they are.
        .padding(.top, 40)
        .padding([.horizontal, .bottom], 8)
        .frame(width: isCollapsed ? 78 : 224)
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
    @Binding var page: Page

    @State private var isHovered = false

    var body: some View {
        Menu {
            Button("Settings", systemImage: "gearshape") {
                page = .settings
            }
            Button("Log out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                Task { await model.logOut() }
            }
        } label: {
            SidebarLabel(title: email, isCollapsed: isCollapsed, isHighlighted: page == .settings || isHovered) {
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


/// Shows whichever limit is closer.
private struct UsageRing: View {
    let usage: Usage?

    var body: some View {
        let share = usage?.meters.map(\.share).max() ?? 0

        Circle()
            .stroke(Color.ink.opacity(0.18), lineWidth: 2.5)
            .overlay {
                Circle()
                    .trim(to: share)
                    .stroke(Color.brand, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .padding(1.25)
            .accessibilityHidden(true)
    }
}
