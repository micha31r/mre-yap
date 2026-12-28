import SwiftUI
import UIKit


/// All emoji by group, and below them the groups.
struct EmojiBoard: View {
    let model: KeyboardModel

    @State private var group = 0

    // Counts the taps on a group, which can also be the one that shows.
    @State private var jumps = 0

    var body: some View {
        let groups = model.emoji.groups

        VStack(alignment: .leading, spacing: 0) {
            Text(groups.isEmpty ? "" : groups[group].name)
                .font(.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Color.faded)
                .padding(.horizontal, 12)
                .frame(height: 20)
            EmojiGrid(model: model, group: $group, jumps: jumps)
            HStack(spacing: 0) {
                Button("ABC") {
                    model.click()
                    model.press(.keys(.letters))
                }
                .accessibilityLabel("letters")
                .frame(width: 48, height: 44)
                .contentShape(.rect)
                ForEach(groups.indices, id: \.self) { index in
                    Button {
                        group = index
                        jumps += 1
                    } label: {
                        Image(systemName: groups[index].icon)
                            .font(.system(size: 15))
                            .foregroundStyle(index == group ? Color.ink : Color.faded)
                            .frame(width: 28, height: 28)
                            .background(index == group ? Color(.systemGray4) : .clear, in: .circle)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(.rect)
                    }
                    .accessibilityLabel(groups[index].name)
                }
                Button("delete", systemImage: "delete.left") {
                    model.click()
                    model.press(.delete)
                }
                .labelStyle(.iconOnly)
                .font(.system(size: 18))
                .buttonRepeatBehavior(.enabled)
                .frame(width: 48, height: 44)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .frame(height: 44)
        }
    }
}


/// SwiftUI would keep every emoji that was shown in memory, and iOS closes a keyboard that
/// uses much.
private struct EmojiGrid: UIViewRepresentable {
    let model: KeyboardModel
    @Binding var group: Int
    let jumps: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> EmojiGridView {
        let view = EmojiGridView()
        view.collection.dataSource = context.coordinator
        view.collection.delegate = context.coordinator
        let hold = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.hold))
        hold.minimumPressDuration = 0.35
        hold.delegate = context.coordinator
        view.collection.addGestureRecognizer(hold)
        return view
    }

    func updateUIView(_ view: EmojiGridView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.followJump(in: view.collection)
    }

    final class Coordinator: NSObject, UICollectionViewDataSource, UICollectionViewDelegate,
        UIGestureRecognizerDelegate {
        var parent: EmojiGrid

        private var seenJumps = 0
        private var menu: (view: KeyMenu, emoji: Emoji)?

        private var groups: [EmojiGroup] {
            parent.model.emoji.groups
        }

        init(_ parent: EmojiGrid) {
            self.parent = parent
        }

        func followJump(in collection: UICollectionView) {
            guard parent.jumps != seenJumps else {
                return
            }

            seenJumps = parent.jumps
            collection.scrollToItem(at: IndexPath(item: 0, section: parent.group), at: .left, animated: false)
            collection.contentOffset.x -= EmojiGridView.sideMargin
        }

        func numberOfSections(in collectionView: UICollectionView) -> Int {
            groups.count
        }

        func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
            groups[section].emoji.count
        }

        func collectionView(
            _ collectionView: UICollectionView,
            cellForItemAt indexPath: IndexPath
        ) -> UICollectionViewCell {
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "emoji", for: indexPath) as! EmojiCell
            cell.label.text = parent.model.emoji.applyTone(to: groups[indexPath.section].emoji[indexPath.item])
            return cell
        }

        func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
            parent.model.pick(groups[indexPath.section].emoji[indexPath.item])
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard let collection = scrollView as? UICollectionView, scrollView.isDragging || scrollView.isDecelerating,
                  let first = collection.indexPathsForVisibleItems.min(), first.section != parent.group else {
                return
            }

            parent.group = first.section
        }

        // Any other emoji is typed as usual when it is held.
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let collection = gesture.view as? UICollectionView,
                  let indexPath = collection.indexPathForItem(at: gesture.location(in: collection)) else {
                return false
            }

            return groups[indexPath.section].emoji[indexPath.item].hasSkinTones
        }

        @objc func hold(_ gesture: UILongPressGestureRecognizer) {
            guard let collection = gesture.view as? UICollectionView, let board = collection.superview else {
                return
            }

            switch gesture.state {
            case .began:
                guard let indexPath = collection.indexPathForItem(at: gesture.location(in: collection)),
                      let cell = collection.cellForItem(at: indexPath) else {
                    return
                }

                let emoji = groups[indexPath.section].emoji[indexPath.item]
                let shown = parent.model.emoji.applyTone(to: emoji)
                let view = KeyMenu(
                    shown,
                    variants: ([emoji.text] + emoji.skinTones).filter { $0 != shown },
                    above: cell.convert(cell.bounds, to: board),
                    touchedAt: gesture.location(in: board).x,
                    in: board
                )
                menu = (view, emoji)
            case .changed:
                menu?.view.select(at: gesture.location(in: board).x)
            default:
                if let menu, gesture.state == .ended {
                    parent.model.pick(menu.emoji, as: menu.view.selected)
                    collection.reloadData()
                }

                menu?.view.removeFromSuperview()
                menu = nil
            }
        }
    }
}


/// Holds the emoji and lets the menu of skin tones reach out of them.
private final class EmojiGridView: UIView {
    static let sideMargin: CGFloat = 8

    let collection: UICollectionView

    private let layout = UICollectionViewFlowLayout()

    init() {
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        layout.sectionInset = UIEdgeInsets(top: 0, left: Self.sideMargin, bottom: 0, right: Self.sideMargin)
        collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: .zero)
        collection.register(EmojiCell.self, forCellWithReuseIdentifier: "emoji")
        collection.showsHorizontalScrollIndicator = false

        // A keyboard gets no touches where it is fully transparent.
        collection.backgroundColor = UIColor(white: 0.5, alpha: 0.01)
        addSubview(collection)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        if collection.frame != bounds {
            let rowCount = max((bounds.height / 38).rounded(.down), 1)
            layout.itemSize = CGSize(width: 44, height: (bounds.height / rowCount).rounded(.down))
            collection.frame = bounds
        }
    }
}


private final class EmojiCell: UICollectionViewCell {
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = .systemFont(ofSize: 30)
        label.textAlignment = .center
        label.frame = contentView.bounds
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(label)
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override var accessibilityLabel: String? {
        get { label.text }
        set {}
    }

    override var isHighlighted: Bool {
        didSet {
            label.alpha = isHighlighted ? 0.5 : 1
        }
    }
}
