import SwiftUI
import UIKit

struct KnobView: View {
    let label: String
    let min: Double
    let max: Double
    let defaultValue: Double
    let value: Double
    let suffix: String
    let onChange: (Double) -> Void

    var body: some View {
        VStack(spacing: 2) {
            KnobUIKitWrapper(value: value, minVal: min, maxVal: max,
                             defaultValue: defaultValue, onChange: onChange)
                .frame(width: 46, height: 46)
            Text(label).font(.caption2).foregroundColor(.gray)
            Text("\(format(value))\(suffix)")
                .font(.caption2.monospaced()).foregroundColor(.white)
        }
    }
    private func format(_ v: Double) -> String {
        if abs(v) < 100 { return String(format: "%.1f", v) }
        return String(format: "%.0f", v)
    }
}

struct KnobUIKitWrapper: UIViewRepresentable {
    let value: Double
    let minVal: Double
    let maxVal: Double
    let defaultValue: Double
    let onChange: (Double) -> Void

    func makeUIView(context: Context) -> KnobUIKitView {
        let v = KnobUIKitView()
        v.configure(minVal: minVal, maxVal: maxVal, defaultValue: defaultValue)
        v.onChange = onChange
        v.setValue(value)
        return v
    }
    func updateUIView(_ uiView: KnobUIKitView, context: Context) {
        if abs(uiView.currentValue - value) > 0.0001 { uiView.setValue(value) }
    }
}

final class KnobUIKitView: UIView {
    private let pan = UIPanGestureRecognizer()
    private var startValue: Double = 0
    private var startLocation: CGPoint = .zero
    private var minVal: Double = -18
    private var maxVal: Double = 18
    private var defaultValue: Double = 0

    private(set) var currentValue: Double = 0
    var onChange: ((Double) -> Void)?
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        layer.cornerRadius = 8
        layer.borderWidth = 1
        layer.borderColor = UIColor(white: 0.35, alpha: 1).cgColor
        label.textAlignment = .center
        label.font = UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .medium)
        label.textColor = .white
        addSubview(label)
        pan.allowedScrollTypesMask = [.continuous, .discrete]
        pan.addTarget(self, action: #selector(handlePan(_:)))
        addGestureRecognizer(pan)
        let dbl = UITapGestureRecognizer(target: self, action: #selector(resetToDefault))
        dbl.numberOfTapsRequired = 2
        addGestureRecognizer(dbl)
    }
    required init?(coder: NSCoder) { fatalError() }

    func configure(minVal: Double, maxVal: Double, defaultValue: Double) {
        self.minVal = minVal; self.maxVal = maxVal; self.defaultValue = defaultValue
    }
    func setValue(_ v: Double) { currentValue = v; setNeedsDisplay() }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 3, dy: 14)
    }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        let translation = g.translation(in: self)
        switch g.state {
        case .began:
            startValue = currentValue
            startLocation = translation
        case .changed, .ended:
            let dy = translation.y - startLocation.y
            let range = maxVal - minVal
            var delta = -Double(dy) / 150.0 * range
            if g.modifierFlags.contains(.shift) { delta *= 0.1 }
            var v = startValue + delta
            if v < minVal { v = minVal }
            if v > maxVal { v = maxVal }
            currentValue = v
            onChange?(v)
            setNeedsDisplay()
        default: break
        }
    }

    @objc private func resetToDefault() {
        currentValue = defaultValue
        onChange?(defaultValue)
        setNeedsDisplay()
    }
}
