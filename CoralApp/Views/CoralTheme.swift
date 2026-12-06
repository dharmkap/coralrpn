import SwiftUI
import UIKit

enum CoralTheme {
    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    // MARK: - Shift Amber Accents

    /// Burnt amber on light titanium faceplate, luminous amber on dark graphite faceplate.
    static let shiftAmber = adaptive(
        light: UIColor(red: 0.62, green: 0.33, blue: 0.00, alpha: 1.0),
        dark: UIColor(red: 0.965, green: 0.675, blue: 0.19, alpha: 1.0)
    )

    static let shiftAmberBright = adaptive(
        light: UIColor(red: 0.76, green: 0.41, blue: 0.00, alpha: 1.0),
        dark: UIColor(red: 1.0, green: 0.80, blue: 0.34, alpha: 1.0)
    )

    /// Subtle tint for amber badges in HelpView / UI contexts.
    static let shiftAmberFill = adaptive(
        light: UIColor(red: 0.80, green: 0.50, blue: 0.06, alpha: 0.14),
        dark: UIColor(red: 0.96, green: 0.72, blue: 0.25, alpha: 0.16)
    )

    // MARK: - Adaptive Chassis (Light Titanium / Dark Graphite)

    static let chassisBackground = adaptive(
        light: UIColor(red: 0.895, green: 0.905, blue: 0.920, alpha: 1.0),
        dark: UIColor(red: 0.082, green: 0.088, blue: 0.098, alpha: 1.0)
    )

    /// Toolbar & soft-menu segmented pill fills.
    static let digitKeyFill = adaptive(
        light: UIColor(white: 1.0, alpha: 1.0),
        dark: UIColor(red: 0.215, green: 0.228, blue: 0.252, alpha: 1.0)
    )

    static let functionKeyFill = adaptive(
        light: UIColor(red: 0.825, green: 0.840, blue: 0.862, alpha: 1.0),
        dark: UIColor(red: 0.125, green: 0.132, blue: 0.148, alpha: 1.0)
    )

    static let keyBorder = adaptive(
        light: UIColor(white: 0.0, alpha: 0.10),
        dark: UIColor(white: 1.0, alpha: 0.09)
    )

    // MARK: - Reflective Matte LCD (Warm Ivory Default + WP-34S Sage Green)

    static let lcdBackgroundTop = Color(red: 0.862, green: 0.858, blue: 0.824)
    static let lcdBackgroundBottom = Color(red: 0.820, green: 0.816, blue: 0.780)
    static let lcdSageTop = Color(red: 0.788, green: 0.835, blue: 0.725)
    static let lcdSageBottom = Color(red: 0.735, green: 0.788, blue: 0.672)
    static let lcdBezel = adaptive(
        light: UIColor(red: 0.36, green: 0.39, blue: 0.43, alpha: 1.0),
        dark: UIColor(red: 0.11, green: 0.118, blue: 0.130, alpha: 1.0)
    )
    static let lcdPrimaryInk = Color(red: 0.07, green: 0.08, blue: 0.09)
    static let lcdSecondaryInk = Color(red: 0.24, green: 0.26, blue: 0.27)
    static let lcdMutedInk = Color(red: 0.42, green: 0.44, blue: 0.43)
    static let lcdDivider = Color.black.opacity(0.16)
    static let lcdChipFill = Color.black.opacity(0.08)
    static let lcdAccentInk = Color(red: 0.68, green: 0.18, blue: 0.12)

    // MARK: - Adaptive Keypad Faceplate (Light Machined Aluminum / Dark Anodized Graphite)

    static let keypadDeckTop = adaptive(
        light: UIColor(red: 0.845, green: 0.858, blue: 0.880, alpha: 1.0),
        dark: UIColor(red: 0.165, green: 0.174, blue: 0.190, alpha: 1.0)
    )
    static let keypadDeckBottom = adaptive(
        light: UIColor(red: 0.785, green: 0.802, blue: 0.828, alpha: 1.0),
        dark: UIColor(red: 0.112, green: 0.118, blue: 0.132, alpha: 1.0)
    )
    static let keypadDeckDivider = adaptive(
        light: UIColor(white: 0.0, alpha: 0.11),
        dark: UIColor(white: 1.0, alpha: 0.09)
    )
    static let keyWell = adaptive(
        light: UIColor(red: 0.64, green: 0.665, blue: 0.705, alpha: 0.72),
        dark: UIColor(red: 0.045, green: 0.048, blue: 0.056, alpha: 1.0)
    )

    // MARK: - Color-Grouped Sculpted 3D Keycaps (Full Light & Dark Adaptation)

    /// 1. Numeric keys (`0`–`9`, `.`, `±`): Sculpted porcelain-white in Light Mode, deep obsidian in Dark Mode.
    static let digitCapTop = adaptive(
        light: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        dark: UIColor(red: 0.165, green: 0.172, blue: 0.188, alpha: 1.0)
    )
    static let digitCapMid = adaptive(
        light: UIColor(red: 0.962, green: 0.966, blue: 0.974, alpha: 1.0),
        dark: UIColor(red: 0.118, green: 0.124, blue: 0.138, alpha: 1.0)
    )
    static let digitCapBottom = adaptive(
        light: UIColor(red: 0.905, green: 0.914, blue: 0.928, alpha: 1.0),
        dark: UIColor(red: 0.082, green: 0.086, blue: 0.098, alpha: 1.0)
    )

    /// 2. Scientific log/hyperbolic keys: Brushed silver-titanium in Light Mode, satin slate in Dark Mode.
    static let functionCapTop = adaptive(
        light: UIColor(red: 0.905, green: 0.918, blue: 0.938, alpha: 1.0),
        dark: UIColor(red: 0.345, green: 0.365, blue: 0.402, alpha: 1.0)
    )
    static let functionCapMid = adaptive(
        light: UIColor(red: 0.848, green: 0.865, blue: 0.890, alpha: 1.0),
        dark: UIColor(red: 0.278, green: 0.296, blue: 0.330, alpha: 1.0)
    )
    static let functionCapBottom = adaptive(
        light: UIColor(red: 0.780, green: 0.800, blue: 0.830, alpha: 1.0),
        dark: UIColor(red: 0.218, green: 0.234, blue: 0.264, alpha: 1.0)
    )

    /// 2b. Trig group (`sin`, `cos`, `tan`): Muted sage-teal metallic finish.
    static let trigCapTop = adaptive(
        light: UIColor(red: 0.815, green: 0.900, blue: 0.880, alpha: 1.0),
        dark: UIColor(red: 0.185, green: 0.325, blue: 0.305, alpha: 1.0)
    )
    static let trigCapMid = adaptive(
        light: UIColor(red: 0.745, green: 0.845, blue: 0.822, alpha: 1.0),
        dark: UIColor(red: 0.142, green: 0.258, blue: 0.242, alpha: 1.0)
    )
    static let trigCapBottom = adaptive(
        light: UIColor(red: 0.665, green: 0.778, blue: 0.752, alpha: 1.0),
        dark: UIColor(red: 0.105, green: 0.198, blue: 0.186, alpha: 1.0)
    )

    /// 2c. Power / Algebraic group (`x²`, `xʸ`, `1/x`): Warm champagne-bronze titanium finish.
    static let powerCapTop = adaptive(
        light: UIColor(red: 0.922, green: 0.885, blue: 0.828, alpha: 1.0),
        dark: UIColor(red: 0.355, green: 0.295, blue: 0.230, alpha: 1.0)
    )
    static let powerCapMid = adaptive(
        light: UIColor(red: 0.865, green: 0.820, blue: 0.752, alpha: 1.0),
        dark: UIColor(red: 0.285, green: 0.235, blue: 0.182, alpha: 1.0)
    )
    static let powerCapBottom = adaptive(
        light: UIColor(red: 0.795, green: 0.742, blue: 0.665, alpha: 1.0),
        dark: UIColor(red: 0.220, green: 0.180, blue: 0.138, alpha: 1.0)
    )

    /// 3. Stack / Memory / Mode row (`x↔y`, `R↓`, `π`, `STO`, `S↔D`): Steel-blue tint group.
    static let memoryCapTop = adaptive(
        light: UIColor(red: 0.805, green: 0.858, blue: 0.925, alpha: 1.0),
        dark: UIColor(red: 0.235, green: 0.305, blue: 0.410, alpha: 1.0)
    )
    static let memoryCapMid = adaptive(
        light: UIColor(red: 0.732, green: 0.795, blue: 0.878, alpha: 1.0),
        dark: UIColor(red: 0.182, green: 0.242, blue: 0.332, alpha: 1.0)
    )
    static let memoryCapBottom = adaptive(
        light: UIColor(red: 0.652, green: 0.722, blue: 0.818, alpha: 1.0),
        dark: UIColor(red: 0.138, green: 0.188, blue: 0.264, alpha: 1.0)
    )

    /// 4. Arithmetic Operators (`÷`, `×`, `−`, `+`) & `EE`: Cool slate-silver in Light Mode, gunmetal in Dark Mode.
    static let operatorCapTop = adaptive(
        light: UIColor(red: 0.835, green: 0.855, blue: 0.885, alpha: 1.0),
        dark: UIColor(red: 0.345, green: 0.368, blue: 0.408, alpha: 1.0)
    )
    static let operatorCapMid = adaptive(
        light: UIColor(red: 0.768, green: 0.792, blue: 0.828, alpha: 1.0),
        dark: UIColor(red: 0.278, green: 0.298, blue: 0.335, alpha: 1.0)
    )
    static let operatorCapBottom = adaptive(
        light: UIColor(red: 0.695, green: 0.722, blue: 0.764, alpha: 1.0),
        dark: UIColor(red: 0.218, green: 0.236, blue: 0.268, alpha: 1.0)
    )

    /// 5. Clear / Backspace (`⌫`, `CLx` / `C`): Muted rose-titanium in Light Mode, crimson-slate in Dark Mode.
    static let clearCapTop = adaptive(
        light: UIColor(red: 0.915, green: 0.825, blue: 0.830, alpha: 1.0),
        dark: UIColor(red: 0.47, green: 0.245, blue: 0.255, alpha: 1.0)
    )
    static let clearCapMid = adaptive(
        light: UIColor(red: 0.862, green: 0.758, blue: 0.765, alpha: 1.0),
        dark: UIColor(red: 0.38, green: 0.185, blue: 0.198, alpha: 1.0)
    )
    static let clearCapBottom = adaptive(
        light: UIColor(red: 0.798, green: 0.682, blue: 0.690, alpha: 1.0),
        dark: UIColor(red: 0.29, green: 0.135, blue: 0.148, alpha: 1.0)
    )

    /// 6. Classic HP yellow-orange `2nd` shift key.
    static let shiftCapTop = Color(red: 1.00, green: 0.78, blue: 0.20)
    static let shiftCapMid = Color(red: 0.96, green: 0.64, blue: 0.08)
    static let shiftCapBottom = Color(red: 0.83, green: 0.49, blue: 0.03)

    /// 7. Classic HP matte black `ENTER ↑` / `=` key.
    static let accentCapTop = Color(red: 0.21, green: 0.22, blue: 0.24)
    static let accentCapMid = Color(red: 0.12, green: 0.13, blue: 0.145)
    static let accentCapBottom = Color(red: 0.055, green: 0.06, blue: 0.07)

    // MARK: - Keycap Foreground Glyphs

    static let digitGlyph = adaptive(
        light: UIColor(red: 0.08, green: 0.095, blue: 0.12, alpha: 1.0),
        dark: UIColor(white: 1.0, alpha: 0.98)
    )

    static let operatorGlyph = adaptive(
        light: UIColor(red: 0.10, green: 0.12, blue: 0.16, alpha: 1.0),
        dark: UIColor(white: 1.0, alpha: 0.98)
    )

    static let clearGlyph = adaptive(
        light: UIColor(red: 0.38, green: 0.09, blue: 0.11, alpha: 1.0),
        dark: UIColor(white: 0.98, alpha: 1.0)
    )

    static let functionGlyph = adaptive(
        light: UIColor(red: 0.10, green: 0.12, blue: 0.16, alpha: 1.0),
        dark: UIColor(white: 0.97, alpha: 1.0)
    )

    static let trigGlyph = adaptive(
        light: UIColor(red: 0.06, green: 0.22, blue: 0.19, alpha: 1.0),
        dark: UIColor(red: 0.80, green: 0.97, blue: 0.93, alpha: 1.0)
    )

    static let powerGlyph = adaptive(
        light: UIColor(red: 0.22, green: 0.15, blue: 0.07, alpha: 1.0),
        dark: UIColor(red: 0.99, green: 0.93, blue: 0.82, alpha: 1.0)
    )

    static let memoryGlyph = adaptive(
        light: UIColor(red: 0.08, green: 0.18, blue: 0.34, alpha: 1.0),
        dark: UIColor(red: 0.82, green: 0.91, blue: 1.0, alpha: 1.0)
    )
}
