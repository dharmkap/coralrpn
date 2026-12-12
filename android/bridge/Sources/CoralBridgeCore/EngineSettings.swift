import CoralEngine
import CoralMath

/// The calculator settings that live in the engine (the iOS Settings screen's Display section).
public struct EngineSettings: Codable, Equatable {
    public var format: String           // "NORM", "FIX", "SCI" or "ENG"
    public var places: Int              // decimal places for FIX, SCI and ENG (0...12)
    public var preferExact: Bool
    public var thousandsSeparator: Bool
    public var siPrefixes: Bool
    public var unlimitedStack: Bool

    init(_ e: CalculatorEngine) {
        switch e.displayFormat {
        case .normal: (format, places) = ("NORM", 4)
        case .fix(let n): (format, places) = ("FIX", n)
        case .sci(let n): (format, places) = ("SCI", n)
        case .eng(let n): (format, places) = ("ENG", n)
        }
        preferExact = e.preferExact
        thousandsSeparator = e.useThousandsSeparator
        siPrefixes = e.useSIPrefixes
        unlimitedStack = e.rpn.mode == .unlimited
    }

    /// Applies these settings; false (nothing changed) for an unknown format or places outside 0...12.
    func apply(to e: inout CalculatorEngine) -> Bool {
        guard (0...12).contains(places) else { return false }
        let display: DisplayFormat
        switch format {
        case "NORM": display = .normal
        case "FIX": display = .fix(places)
        case "SCI": display = .sci(places)
        case "ENG": display = .eng(places)
        default: return false
        }
        e.displayFormat = display
        e.preferExact = preferExact
        e.useThousandsSeparator = thousandsSeparator
        e.useSIPrefixes = siPrefixes
        e.rpn.mode = unlimitedStack ? .unlimited : .classic4
        return true
    }
}
