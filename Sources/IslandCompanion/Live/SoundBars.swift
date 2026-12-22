import SwiftUI

/// Core Animation runs these in the system's render process, so the island itself stays idle while music plays.
struct SoundBars: NSViewRepresentable {
    let color: NSColor
    let isMoving: Bool

    func makeNSView(context: Context) -> BarsView { BarsView() }
    func updateNSView(_ view: BarsView, context: Context) { view.update(color: color, isMoving: isMoving) }

    final class BarsView: NSView {
        private static let heights: [[CGFloat]] = [[0.35, 0.8, 0.45, 0.65], [0.7, 0.4, 1, 0.5], [0.5, 1, 0.6, 0.85], [0.85, 0.45, 0.75, 0.35], [0.4, 0.65, 0.3, 0.7]]
        private static let still: CGFloat = 0.22
        private static let barWidth: CGFloat = 2.2
        private let bars = heights.map { _ in CALayer() }
        private var isMoving = false

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            for bar in bars {
                bar.cornerRadius = Self.barWidth / 2
                bar.transform = CATransform3DMakeScale(1, Self.still, 1)
                layer?.addSublayer(bar)
            }
        }

        required init?(coder: NSCoder) { nil }

        override func layout() {
            super.layout()
            let step = (bounds.width - Self.barWidth) / CGFloat(bars.count - 1)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for (index, bar) in bars.enumerated() {
                bar.bounds = CGRect(x: 0, y: 0, width: Self.barWidth, height: bounds.height)
                bar.position = CGPoint(x: Self.barWidth / 2 + step * CGFloat(index), y: bounds.midY)
            }
            CATransaction.commit()
        }

        // AppKit drops running animations when a view leaves its window.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil, isMoving { move() }
        }

        func update(color: NSColor, isMoving: Bool) {
            for bar in bars { bar.backgroundColor = color.cgColor }
            guard isMoving != self.isMoving else { return }
            self.isMoving = isMoving
            isMoving ? move() : bars.forEach { $0.removeAnimation(forKey: "move") }
        }

        private func move() {
            for (index, bar) in bars.enumerated() {
                let heights = Self.heights[index]
                let animation = CAKeyframeAnimation(keyPath: "transform.scale.y")
                animation.values = heights + [heights[0]]
                animation.duration = 1.1 + Double(index) * 0.13
                animation.repeatCount = .infinity
                animation.calculationMode = .cubic
                bar.add(animation, forKey: "move")
            }
        }
    }
}
