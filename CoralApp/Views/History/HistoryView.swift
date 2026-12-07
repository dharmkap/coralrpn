import SwiftUI
import CoralEngine

struct HistoryView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var explainedRecord: CalcHistoryRecord? = nil
    @State private var showingClearConfirmation = false

    private var filtered: [CalcHistoryRecord] {
        if searchText.isEmpty { return vm.engine.recentHistory }
        return vm.engine.recentHistory.filter {
            $0.expression.localizedCaseInsensitiveContains(searchText) ||
            $0.formattedResult.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if filtered.isEmpty {
                    ContentUnavailableView(
                        "No History Yet",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("Completed RPN and Algebraic calculations appear here.")
                    )
                } else {
                    List(filtered) { item in
                        HStack(spacing: 10) {
                            Button {
                                vm.perform(.pushValue(item.result))
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.expression)
                                            .font(.system(.subheadline, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                        Text(item.formattedResult)
                                            .font(.system(.title3, design: .monospaced).weight(.semibold))
                                            .foregroundStyle(.primary)
                                    }
                                    Spacer()
                                    Text(item.mode.rawValue)
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(Color(.tertiarySystemFill), in: Capsule())
                                        .foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                explainedRecord = item
                            } label: {
                                Image(systemName: "sparkles")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                                    .frame(width: 30, height: 30)
                                    .background(Color.accentColor.opacity(0.12), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Explain calculation")
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search history")
            .confirmationDialog(
                "Clear all calculation history?",
                isPresented: $showingClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("Clear History", role: .destructive) {
                    vm.engine.recentHistory.removeAll()
                    CoralPersistenceController.shared.clearHistory()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes all saved calculations from your History Tape.")
            }
            .navigationTitle("History Tape")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !vm.engine.recentHistory.isEmpty {
                        Button("Clear", role: .destructive) {
                            showingClearConfirmation = true
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    if !vm.engine.recentHistory.isEmpty {
                        ShareLink(item: exportTapeText) {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $explainedRecord) { record in
                HistoryExplainSheet(record: record)
            }
            #if DEBUG
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                if let idx = args.firstIndex(of: "-coralDemo"), idx + 1 < args.count, args[idx + 1] == "history_explain" {
                    explainedRecord = vm.engine.recentHistory.first
                }
            }
            #endif
        }
    }

    private var exportTapeText: String {
        vm.engine.recentHistory.map { "[\($0.mode.rawValue)] \($0.expression) = \($0.formattedResult)" }.joined(separator: "\n")
    }
}

private struct HistoryExplainSheet: View {
    let record: CalcHistoryRecord
    @Environment(\.dismiss) private var dismiss
    @State private var explanation: String = ""
    @State private var usedAI: Bool = false
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.expression)
                            .font(.system(.subheadline, design: .monospaced))
                            .foregroundStyle(.secondary)
                        MathPrettyView(
                            text: record.formattedResult,
                            fontSize: 28,
                            weight: .semibold,
                            color: .primary
                        )
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if isLoading {
                        ProgressView("Analyzing step-by-step…")
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 20)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 5) {
                                Image(systemName: "sparkles")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                                Text(usedAI ? "Apple Intelligence Explanation" : "Step-by-Step Breakdown")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                            }
                            Text(.init(explanation))
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Explain Result")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                let res = await CoralAIService.shared.explainCalculation(record: record)
                explanation = res.explanation
                usedAI = res.usedAppleIntelligence
                isLoading = false
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
