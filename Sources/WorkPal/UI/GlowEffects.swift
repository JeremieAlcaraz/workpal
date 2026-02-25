import AppKit

enum GlowEffects {
    enum Style {
        case subtle
        case intense
    }

    static func applyAnimatedTriColorGlow(to view: NSView, cornerRadius: CGFloat = 16, style: Style = .intense) {
        guard let layer = view.layer else { return }

        layer.removeAllAnimations()
        layer.sublayers?.removeAll(where: { $0.name == "workpal.glow.gradient" || $0.name == "workpal.glow.ring" })
        layer.masksToBounds = false
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        layer.allowsEdgeAntialiasing = true
        layer.borderWidth = style == .subtle ? 1.6 : 1.35
        layer.shadowOpacity = style == .subtle ? 0.52 : 0.92
        layer.shadowRadius = style == .subtle ? 11 : 22
        layer.shadowOffset = .zero
        layer.shadowPath = CGPath(
            roundedRect: layer.bounds,
            cornerWidth: cornerRadius,
            cornerHeight: cornerRadius,
            transform: nil
        )

        let glowColors: [CGColor] = [
            CatppuccinFrappeTheme.rosewater.withAlphaComponent(0.95).cgColor,
            CatppuccinFrappeTheme.blue.withAlphaComponent(0.95).cgColor,
            CatppuccinFrappeTheme.mauve.withAlphaComponent(0.95).cgColor,
            CatppuccinFrappeTheme.rosewater.withAlphaComponent(0.95).cgColor
        ]

        layer.shadowColor = glowColors[0]
        layer.borderColor = glowColors[0]

        let shadowAnimation = CAKeyframeAnimation(keyPath: "shadowColor")
        shadowAnimation.values = glowColors
        shadowAnimation.keyTimes = [0.0, 0.33, 0.66, 1.0]
        shadowAnimation.duration = style == .subtle ? 3.8 : 2.8
        shadowAnimation.repeatCount = .infinity
        shadowAnimation.isRemovedOnCompletion = false
        shadowAnimation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(shadowAnimation, forKey: "workpal.shadowColorPulse")

        let borderAnimation = CAKeyframeAnimation(keyPath: "borderColor")
        borderAnimation.values = glowColors
        borderAnimation.keyTimes = [0.0, 0.33, 0.66, 1.0]
        borderAnimation.duration = style == .subtle ? 3.8 : 2.8
        borderAnimation.repeatCount = .infinity
        borderAnimation.isRemovedOnCompletion = false
        borderAnimation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(borderAnimation, forKey: "workpal.borderColorPulse")

        let shadowRadius = CABasicAnimation(keyPath: "shadowRadius")
        shadowRadius.fromValue = style == .subtle ? 10 : 15
        shadowRadius.toValue = style == .subtle ? 12 : 28
        shadowRadius.duration = style == .subtle ? 2.4 : 1.6
        shadowRadius.autoreverses = true
        shadowRadius.repeatCount = .infinity
        shadowRadius.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(shadowRadius, forKey: "workpal.shadowRadiusPulse")
    }
}
