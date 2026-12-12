// FoundationEssentials on Android: full Foundation links ICU's 34 MB of Unicode data, which Coral never uses.
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
#if canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#endif

/// SI 7-base dimensional exponents: [Length(m), Mass(kg), Time(s), Current(A), Temp(K), Amount(mol), Luminosity(cd)].
public struct DimensionVector: Sendable, Hashable, Codable {
    public var length: Int
    public var mass: Int
    public var time: Int
    public var current: Int
    public var temperature: Int
    public var amount: Int
    public var luminosity: Int

    public static let dimensionless = DimensionVector()
    public static let lengthDim = DimensionVector(length: 1)
    public static let massDim = DimensionVector(mass: 1)
    public static let timeDim = DimensionVector(time: 1)
    public static let areaDim = DimensionVector(length: 2)
    public static let volumeDim = DimensionVector(length: 3)
    public static let speedDim = DimensionVector(length: 1, time: -1)
    public static let accelDim = DimensionVector(length: 1, time: -2)
    public static let forceDim = DimensionVector(length: 1, mass: 1, time: -2)
    public static let energyDim = DimensionVector(length: 2, mass: 1, time: -2)
    public static let powerDim = DimensionVector(length: 2, mass: 1, time: -3)
    public static let pressureDim = DimensionVector(length: -1, mass: 1, time: -2)
    public static let tempDim = DimensionVector(temperature: 1)
    public static let frequencyDim = DimensionVector(time: -1)
    public static let chargeDim = DimensionVector(time: 1, current: 1)
    public static let voltageDim = DimensionVector(length: 2, mass: 1, time: -3, current: -1)
    public static let resistanceDim = DimensionVector(length: 2, mass: 1, time: -3, current: -2)

    public init(length: Int = 0, mass: Int = 0, time: Int = 0, current: Int = 0, temperature: Int = 0, amount: Int = 0, luminosity: Int = 0) {
        self.length = length
        self.mass = mass
        self.time = time
        self.current = current
        self.temperature = temperature
        self.amount = amount
        self.luminosity = luminosity
    }

    public var isDimensionless: Bool { self == .dimensionless }

    public static func + (a: DimensionVector, b: DimensionVector) -> DimensionVector {
        DimensionVector(
            length: a.length + b.length,
            mass: a.mass + b.mass,
            time: a.time + b.time,
            current: a.current + b.current,
            temperature: a.temperature + b.temperature,
            amount: a.amount + b.amount,
            luminosity: a.luminosity + b.luminosity
        )
    }

    public static func - (a: DimensionVector, b: DimensionVector) -> DimensionVector {
        DimensionVector(
            length: a.length - b.length,
            mass: a.mass - b.mass,
            time: a.time - b.time,
            current: a.current - b.current,
            temperature: a.temperature - b.temperature,
            amount: a.amount - b.amount,
            luminosity: a.luminosity - b.luminosity
        )
    }

    public func scaled(by k: Int) -> DimensionVector {
        DimensionVector(
            length: length * k, mass: mass * k, time: time * k,
            current: current * k, temperature: temperature * k,
            amount: amount * k, luminosity: luminosity * k
        )
    }

    /// Canonical SI symbol for well-known derived dimensions.
    public var canonicalSISymbol: String {
        switch self {
        case .dimensionless: return ""
        case .lengthDim: return "m"
        case .massDim: return "kg"
        case .timeDim: return "s"
        case .areaDim: return "m²"
        case .volumeDim: return "m³"
        case .speedDim: return "m/s"
        case .accelDim: return "m/s²"
        case .forceDim: return "N"
        case .energyDim: return "J"
        case .powerDim: return "W"
        case .pressureDim: return "Pa"
        case .tempDim: return "K"
        case .frequencyDim: return "Hz"
        case .chargeDim: return "C"
        case .voltageDim: return "V"
        case .resistanceDim: return "Ω"
        default:
            var parts: [String] = []
            let pairs: [(String, Int)] = [
                ("m", length), ("kg", mass), ("s", time), ("A", current),
                ("K", temperature), ("mol", amount), ("cd", luminosity)
            ]
            for (sym, exp) in pairs where exp != 0 {
                parts.append(exp == 1 ? sym : "\(sym)^\(exp)")
            }
            return parts.joined(separator: "·")
        }
    }
}

public enum UnitCategory: String, Sendable, Hashable, Codable, CaseIterable {
    case length = "Length"
    case mass = "Mass"
    case time = "Time"
    case speed = "Speed"
    case area = "Area"
    case volume = "Volume"
    case force = "Force"
    case energy = "Energy"
    case power = "Power"
    case pressure = "Pressure"
    case temperature = "Temperature"
    case frequency = "Frequency"
    case electrical = "Electrical"
}

public struct UnitDefinition: Sendable, Hashable, Codable, Identifiable {
    public var id: String { symbol }
    public let symbol: String
    public let name: String
    public let category: UnitCategory
    public let dimension: DimensionVector
    /// Conversion to SI base unit: `siValue = (value + preOffset) * scaleToSI`
    public let scaleToSI: BigDecimal
    public let preOffset: BigDecimal

    public init(symbol: String, name: String, category: UnitCategory, dimension: DimensionVector, scaleToSI: BigDecimal, preOffset: BigDecimal = .zero) {
        self.symbol = symbol
        self.name = name
        self.category = category
        self.dimension = dimension
        self.scaleToSI = scaleToSI
        self.preOffset = preOffset
    }

    public func toSI(_ value: BigDecimal) -> BigDecimal {
        (value + preOffset) * scaleToSI
    }

    public func fromSI(_ siValue: BigDecimal) -> BigDecimal {
        (siValue / scaleToSI) - preOffset
    }
}

/// First-class unit-tagged physical quantity supporting dimensional analysis & automatic conversion.
public struct UnitQuantity: Sendable, Hashable, Codable, CustomStringConvertible {
    public let value: BigDecimal
    public let unitSymbol: String
    public let dimension: DimensionVector
    /// Scale factor from this unit to SI base (used when unit is compound or from catalog).
    public let scaleToSI: BigDecimal
    public let preOffset: BigDecimal

    public init(value: BigDecimal, unit: UnitDefinition) {
        self.value = value
        self.unitSymbol = unit.symbol
        self.dimension = unit.dimension
        self.scaleToSI = unit.scaleToSI
        self.preOffset = unit.preOffset
    }

    public init(siValue: BigDecimal, dimension: DimensionVector) {
        self.value = siValue
        self.unitSymbol = dimension.canonicalSISymbol
        self.dimension = dimension
        self.scaleToSI = .one
        self.preOffset = .zero
    }

    public var siValue: BigDecimal {
        (value + preOffset) * scaleToSI
    }

    public func converted(to target: UnitDefinition) -> UnitQuantity? {
        guard dimension == target.dimension else { return nil }
        return UnitQuantity(value: target.fromSI(siValue), unit: target)
    }

    public static func + (lhs: UnitQuantity, rhs: UnitQuantity) -> UnitQuantity? {
        guard lhs.dimension == rhs.dimension else { return nil }
        let sumSI = lhs.siValue + rhs.siValue
        let inLhsUnit = (sumSI / lhs.scaleToSI) - lhs.preOffset
        return UnitQuantity(
            value: inLhsUnit,
            unit: UnitDefinition(symbol: lhs.unitSymbol, name: lhs.unitSymbol, category: .length, dimension: lhs.dimension, scaleToSI: lhs.scaleToSI, preOffset: lhs.preOffset)
        )
    }

    public static func - (lhs: UnitQuantity, rhs: UnitQuantity) -> UnitQuantity? {
        guard lhs.dimension == rhs.dimension else { return nil }
        let diffSI = lhs.siValue - rhs.siValue
        let inLhsUnit = (diffSI / lhs.scaleToSI) - lhs.preOffset
        return UnitQuantity(
            value: inLhsUnit,
            unit: UnitDefinition(symbol: lhs.unitSymbol, name: lhs.unitSymbol, category: .length, dimension: lhs.dimension, scaleToSI: lhs.scaleToSI, preOffset: lhs.preOffset)
        )
    }

    public static func * (lhs: UnitQuantity, rhs: UnitQuantity) -> UnitQuantity {
        let newDim = lhs.dimension + rhs.dimension
        return UnitQuantity(siValue: lhs.siValue * rhs.siValue, dimension: newDim)
    }

    public static func / (lhs: UnitQuantity, rhs: UnitQuantity) -> UnitQuantity? {
        if rhs.siValue.isZero { return nil }
        let newDim = lhs.dimension - rhs.dimension
        return UnitQuantity(siValue: lhs.siValue / rhs.siValue, dimension: newDim)
    }

    public func scaled(by factor: BigDecimal) -> UnitQuantity {
        UnitQuantity(
            value: value * factor,
            unit: UnitDefinition(symbol: unitSymbol, name: unitSymbol, category: .length, dimension: dimension, scaleToSI: scaleToSI, preOffset: preOffset)
        )
    }

    public var description: String {
        let num = value.rounded(toSignificantDigits: 10).description
        return unitSymbol.isEmpty ? num : "\(num) \(unitSymbol)"
    }
}

/// Physical constant (CODATA 2022) with exact/high-precision value and SI units.
public struct PhysicalConstant: Sendable, Hashable, Identifiable {
    public var id: String { symbol }
    public let symbol: String
    public let name: String
    public let quantity: UnitQuantity
}

/// Built-in catalog of SI/Imperial units and CODATA physical constants.
public enum UnitCatalog {
    public static let allUnits: [UnitDefinition] = [
        // Length
        UnitDefinition(symbol: "m", name: "Meter", category: .length, dimension: .lengthDim, scaleToSI: .one),
        UnitDefinition(symbol: "km", name: "Kilometer", category: .length, dimension: .lengthDim, scaleToSI: BigDecimal(1000)),
        UnitDefinition(symbol: "cm", name: "Centimeter", category: .length, dimension: .lengthDim, scaleToSI: BigDecimal("0.01")!),
        UnitDefinition(symbol: "mm", name: "Millimeter", category: .length, dimension: .lengthDim, scaleToSI: BigDecimal("0.001")!),
        UnitDefinition(symbol: "in", name: "Inch", category: .length, dimension: .lengthDim, scaleToSI: BigDecimal("0.0254")!),
        UnitDefinition(symbol: "ft", name: "Foot", category: .length, dimension: .lengthDim, scaleToSI: BigDecimal("0.3048")!),
        UnitDefinition(symbol: "yd", name: "Yard", category: .length, dimension: .lengthDim, scaleToSI: BigDecimal("0.9144")!),
        UnitDefinition(symbol: "mi", name: "Mile", category: .length, dimension: .lengthDim, scaleToSI: BigDecimal("1609.344")!),
        UnitDefinition(symbol: "nmi", name: "Nautical Mile", category: .length, dimension: .lengthDim, scaleToSI: BigDecimal(1852)),

        // Mass
        UnitDefinition(symbol: "kg", name: "Kilogram", category: .mass, dimension: .massDim, scaleToSI: .one),
        UnitDefinition(symbol: "g", name: "Gram", category: .mass, dimension: .massDim, scaleToSI: BigDecimal("0.001")!),
        UnitDefinition(symbol: "mg", name: "Milligram", category: .mass, dimension: .massDim, scaleToSI: BigDecimal("1e-6")!),
        UnitDefinition(symbol: "lb", name: "Pound", category: .mass, dimension: .massDim, scaleToSI: BigDecimal("0.45359237")!),
        UnitDefinition(symbol: "oz", name: "Ounce", category: .mass, dimension: .massDim, scaleToSI: BigDecimal("0.028349523125")!),

        // Time
        UnitDefinition(symbol: "s", name: "Second", category: .time, dimension: .timeDim, scaleToSI: .one),
        UnitDefinition(symbol: "ms", name: "Millisecond", category: .time, dimension: .timeDim, scaleToSI: BigDecimal("0.001")!),
        UnitDefinition(symbol: "min", name: "Minute", category: .time, dimension: .timeDim, scaleToSI: BigDecimal(60)),
        UnitDefinition(symbol: "h", name: "Hour", category: .time, dimension: .timeDim, scaleToSI: BigDecimal(3600)),
        UnitDefinition(symbol: "day", name: "Day", category: .time, dimension: .timeDim, scaleToSI: BigDecimal(86400)),

        // Speed
        UnitDefinition(symbol: "m/s", name: "Meters per second", category: .speed, dimension: .speedDim, scaleToSI: .one),
        UnitDefinition(symbol: "km/h", name: "Kilometers per hour", category: .speed, dimension: .speedDim, scaleToSI: BigDecimal(1000) / BigDecimal(3600)),
        UnitDefinition(symbol: "mph", name: "Miles per hour", category: .speed, dimension: .speedDim, scaleToSI: BigDecimal("0.44704")!),
        UnitDefinition(symbol: "kt", name: "Knot", category: .speed, dimension: .speedDim, scaleToSI: BigDecimal(1852) / BigDecimal(3600)),

        // Area & Volume
        UnitDefinition(symbol: "m²", name: "Square Meter", category: .area, dimension: .areaDim, scaleToSI: .one),
        UnitDefinition(symbol: "ft²", name: "Square Foot", category: .area, dimension: .areaDim, scaleToSI: BigDecimal("0.09290304")!),
        UnitDefinition(symbol: "m³", name: "Cubic Meter", category: .volume, dimension: .volumeDim, scaleToSI: .one),
        UnitDefinition(symbol: "L", name: "Liter", category: .volume, dimension: .volumeDim, scaleToSI: BigDecimal("0.001")!),
        UnitDefinition(symbol: "gal", name: "US Gallon", category: .volume, dimension: .volumeDim, scaleToSI: BigDecimal("0.003785411784")!),

        // Force, Energy, Power, Pressure
        UnitDefinition(symbol: "N", name: "Newton", category: .force, dimension: .forceDim, scaleToSI: .one),
        UnitDefinition(symbol: "lbf", name: "Pound-force", category: .force, dimension: .forceDim, scaleToSI: BigDecimal("4.4482216152605")!),
        UnitDefinition(symbol: "J", name: "Joule", category: .energy, dimension: .energyDim, scaleToSI: .one),
        UnitDefinition(symbol: "kJ", name: "Kilojoule", category: .energy, dimension: .energyDim, scaleToSI: BigDecimal(1000)),
        UnitDefinition(symbol: "cal", name: "Calorie", category: .energy, dimension: .energyDim, scaleToSI: BigDecimal("4.184")!),
        UnitDefinition(symbol: "kWh", name: "Kilowatt-hour", category: .energy, dimension: .energyDim, scaleToSI: BigDecimal(3_600_000)),
        UnitDefinition(symbol: "eV", name: "Electronvolt", category: .energy, dimension: .energyDim, scaleToSI: BigDecimal("1.602176634e-19")!),
        UnitDefinition(symbol: "W", name: "Watt", category: .power, dimension: .powerDim, scaleToSI: .one),
        UnitDefinition(symbol: "kW", name: "Kilowatt", category: .power, dimension: .powerDim, scaleToSI: BigDecimal(1000)),
        UnitDefinition(symbol: "hp", name: "Horsepower", category: .power, dimension: .powerDim, scaleToSI: BigDecimal("745.69987158227")!),
        UnitDefinition(symbol: "Pa", name: "Pascal", category: .pressure, dimension: .pressureDim, scaleToSI: .one),
        UnitDefinition(symbol: "kPa", name: "Kilopascal", category: .pressure, dimension: .pressureDim, scaleToSI: BigDecimal(1000)),
        UnitDefinition(symbol: "bar", name: "Bar", category: .pressure, dimension: .pressureDim, scaleToSI: BigDecimal(100_000)),
        UnitDefinition(symbol: "atm", name: "Atmosphere", category: .pressure, dimension: .pressureDim, scaleToSI: BigDecimal(101_325)),
        UnitDefinition(symbol: "psi", name: "PSI", category: .pressure, dimension: .pressureDim, scaleToSI: BigDecimal("6894.757293168")!),

        // Temperature
        UnitDefinition(symbol: "K", name: "Kelvin", category: .temperature, dimension: .tempDim, scaleToSI: .one),
        UnitDefinition(symbol: "°C", name: "Celsius", category: .temperature, dimension: .tempDim, scaleToSI: .one, preOffset: BigDecimal("273.15")!),
        UnitDefinition(symbol: "°F", name: "Fahrenheit", category: .temperature, dimension: .tempDim, scaleToSI: BigDecimal(5) / BigDecimal(9), preOffset: BigDecimal("459.67")!),

        // Frequency & Electrical
        UnitDefinition(symbol: "Hz", name: "Hertz", category: .frequency, dimension: .frequencyDim, scaleToSI: .one),
        UnitDefinition(symbol: "kHz", name: "Kilohertz", category: .frequency, dimension: .frequencyDim, scaleToSI: BigDecimal(1000)),
        UnitDefinition(symbol: "MHz", name: "Megahertz", category: .frequency, dimension: .frequencyDim, scaleToSI: BigDecimal(1_000_000)),
        UnitDefinition(symbol: "V", name: "Volt", category: .electrical, dimension: .voltageDim, scaleToSI: .one),
        UnitDefinition(symbol: "Ω", name: "Ohm", category: .electrical, dimension: .resistanceDim, scaleToSI: .one),
        UnitDefinition(symbol: "C", name: "Coulomb", category: .electrical, dimension: .chargeDim, scaleToSI: .one)
    ]

    public static func unit(symbol: String) -> UnitDefinition? {
        allUnits.first { $0.symbol == symbol }
    }

    public static let physicalConstants: [PhysicalConstant] = [
        PhysicalConstant(symbol: "c", name: "Speed of light", quantity: UnitQuantity(siValue: BigDecimal(299_792_458), dimension: .speedDim)),
        PhysicalConstant(symbol: "h", name: "Planck constant", quantity: UnitQuantity(siValue: BigDecimal("6.62607015e-34")!, dimension: DimensionVector(length: 2, mass: 1, time: -1))),
        PhysicalConstant(symbol: "G", name: "Gravitational constant", quantity: UnitQuantity(siValue: BigDecimal("6.67430e-11")!, dimension: DimensionVector(length: 3, mass: -1, time: -2))),
        PhysicalConstant(symbol: "g₀", name: "Standard gravity", quantity: UnitQuantity(siValue: BigDecimal("9.80665")!, dimension: .accelDim)),
        PhysicalConstant(symbol: "k_B", name: "Boltzmann constant", quantity: UnitQuantity(siValue: BigDecimal("1.380649e-23")!, dimension: DimensionVector(length: 2, mass: 1, time: -2, temperature: -1))),
        PhysicalConstant(symbol: "N_A", name: "Avogadro constant", quantity: UnitQuantity(siValue: BigDecimal("6.02214076e23")!, dimension: DimensionVector(amount: -1))),
        PhysicalConstant(symbol: "e₀", name: "Elementary charge", quantity: UnitQuantity(siValue: BigDecimal("1.602176634e-19")!, dimension: .chargeDim)),
        PhysicalConstant(symbol: "R", name: "Molar gas constant", quantity: UnitQuantity(siValue: BigDecimal("8.314462618")!, dimension: DimensionVector(length: 2, mass: 1, time: -2, temperature: -1, amount: -1))),
        PhysicalConstant(symbol: "m_e", name: "Electron mass", quantity: UnitQuantity(siValue: BigDecimal("9.1093837015e-31")!, dimension: .massDim)),
        PhysicalConstant(symbol: "m_p", name: "Proton mass", quantity: UnitQuantity(siValue: BigDecimal("1.67262192369e-27")!, dimension: .massDim))
    ]
}
