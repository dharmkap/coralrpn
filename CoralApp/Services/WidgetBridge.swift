import Foundation
import WidgetKit
import CoralEngine

/// Hands the last result to the CoralWidget extension through the shared App Group.
/// The keys and IDs are duplicated in CoralWidget/CoralWidget.swift; keep both in step.
enum WidgetBridge {
    static let appGroupID = "group.com.coralrpn.calculator"
    static let widgetKind = "CoralLastResult"

    static func publish(_ record: CalcHistoryRecord) {
        guard let shared = UserDefaults(suiteName: appGroupID) else { return }
        shared.set(record.formattedResult, forKey: "lastResult")
        shared.set(record.expression, forKey: "lastExpression")
        shared.set(record.timestamp, forKey: "lastUpdated")
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
    }
}
