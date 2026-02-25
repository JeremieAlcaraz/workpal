import AppKit

enum GlowEffects {
    static func applyAnimatedTriColorGlow(to view: NSView, cornerRadius: CGFloat = 16) {
        guard let layer = view.layer else { return }

        layer.masksToBounds = false
        layer.cornerRadius = cornerRadius
        layer.shadowOpacity = 0.95
        layer.shadowRadius = 26
        layer.shadowOffset = .zero

        let colors: [CGColor] = [
            CatppuccinFrappeTheme.rosewater.withAlphaComponent(0.75).cgColor,
            CatppuccinFrappeTheme.blue.withAlphaComponent(0.75).cgColor,
            CatppuccinFrappeTheme.mauve.withAlphaComponent(0.75).cgColor,
            CatppuccinFrappeTheme.rosewater.withAlphaComponent(0.75).cgColor
        ]

        layer.shadowColor = colors[0]

        let animation = CAKeyframeAnimation(keyPath: "shadowColor")
        animation.values = colors
        animation.keyTimes = [0.0, 0.33, 0.66, 1.0]
        animation.duration = 3.2
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

        layer.add(animation, forKey: "workpal.shadowColorPulse")
    }
}
