import CoralEngine
import CoralMath
import Foundation

// Workspaces (UNIT, STAT, MAT, …) talk to the engine through two JSON shapes, so JNI stays a
// handful of functions: a Query reads data without changing anything, a Command changes the
// engine through perform (so it's undoable) and returns the display state.

public enum BridgeQuery: Decodable {
    /// The unit catalog, physical constants and X as a plain decimal, for the UNIT screen.
    case units
    /// A quick conversion preview: the formatted result, or null if the units don't match.
    case convert(value: String, from: String, to: String)
}

public enum BridgeCommand: Decodable {
    case pushConversion(value: String, from: String, to: String)
    case pushConstant(symbol: String)
}

extension BridgeSession {
    public func queryJSON(_ json: String) -> String {
        guard let query = try? JSONDecoder().decode(BridgeQuery.self, from: Data(json.utf8)) else {
            return #"{"bridgeError":"unknown query"}"#
        }
        switch query {
        case .units:
            return Self.encode(UnitsReply(engine: engine))
        case .convert(let value, let from, let to):
            return Self.encode(["result": Self.conversion(value, from, to).map { engine.format(.quantity($0)) }])
        }
    }

    /// Runs a command; false if it doesn't decode as one (the caller then tries a CalcAction).
    mutating func performCommand(_ json: String) -> Bool {
        guard let command = try? JSONDecoder().decode(BridgeCommand.self, from: Data(json.utf8)) else { return false }
        switch command {
        case .pushConversion(let value, let from, let to):
            if let q = Self.conversion(value, from, to) { perform(.pushValue(.quantity(q))) }
        case .pushConstant(let symbol):
            if let c = UnitCatalog.physicalConstants.first(where: { $0.symbol == symbol }) {
                perform(.pushValue(.quantity(c.quantity)))
            }
        }
        return true
    }

    static func conversion(_ value: String, _ from: String, _ to: String) -> UnitQuantity? {
        guard let v = BigDecimal(value.trimmingCharacters(in: .whitespaces)),
              let f = UnitCatalog.unit(symbol: from), let t = UnitCatalog.unit(symbol: to) else { return nil }
        return UnitQuantity(value: v, unit: f).converted(to: t)
    }
}

struct UnitsReply: Encodable {
    struct Unit: Encodable { var symbol, name, category: String }
    struct Constant: Encodable { var symbol, name, value: String }
    var categories = UnitCategory.allCases.map(\.rawValue)
    var units = UnitCatalog.allUnits.map { Unit(symbol: $0.symbol, name: $0.name, category: $0.category.rawValue) }
    var constants = UnitCatalog.physicalConstants.map { Constant(symbol: $0.symbol, name: $0.name, value: $0.quantity.description) }
    /// X as a plain decimal to start the converter with, as iOS does; empty when X is zero or not a number.
    var x: String

    init(engine: CalculatorEngine) {
        if let d = engine.currentValue.decimalValue, !d.isZero { x = d.description } else { x = "" }
    }
}
