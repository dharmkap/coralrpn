import SwiftUI
import CoralMath
import CoralEngine

struct AIAssistantView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var queryText = ""
    @State private var isThinking = false
    @State private var showingScanner = false
    @State private var showExamplesExpanded = false

    private let samplePrompts = [
        "3*pi/2 + 4/5",
        "Convert 100 km to mi",
        "Monthly payment on 400000 at 6.5% for 30 years",
        "GCD of 48 and 18",
        "Hypotenuse of 5 and 12",
        "15% of 240"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Status pill
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                    Text(CoralAIService.shared.isAppleIntelligenceAvailable
                         ? "On-Device Apple Intelligence + Coral Exact Engine"
                         : "On-Device Coral Smart Solver (100% Offline)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color(.secondarySystemGroupedBackground))

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if vm.aiResponses.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Ask in Plain English")
                                    .font(.headline)
                                Text("Coral translates your question into an expression, computes it with the exact CoralCore engine—never LLM guesswork—and shows the expression and RPN keystrokes so you can check it.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)

                                if !vm.recentAIPrompts.isEmpty {
                                    HStack {
                                        Text("Recent")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Button("Clear Recent") {
                                            vm.recentAIPrompts.removeAll()
                                        }
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.secondary)
                                    }
                                    .padding(.top, 4)

                                    ForEach(vm.recentAIPrompts, id: \.self) { recent in
                                        HStack(spacing: 8) {
                                            Button {
                                                queryText = recent
                                                runQuery()
                                            } label: {
                                                HStack {
                                                    Image(systemName: "clock.arrow.circlepath")
                                                        .font(.caption)
                                                        .foregroundStyle(Color.accentColor)
                                                    Text(recent)
                                                        .font(.subheadline)
                                                        .foregroundStyle(.primary)
                                                        .lineLimit(2)
                                                        .multilineTextAlignment(.leading)
                                                    Spacer()
                                                }
                                                .contentShape(Rectangle())
                                            }
                                            .buttonStyle(.plain)

                                            Button {
                                                withAnimation(.easeOut(duration: 0.15)) {
                                                    vm.recentAIPrompts.removeAll { $0 == recent }
                                                }
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .font(.subheadline)
                                                    .foregroundStyle(.tertiary)
                                                    .frame(width: 28, height: 28)
                                                    .contentShape(Rectangle())
                                            }
                                            .buttonStyle(.plain)
                                            .accessibilityLabel("Delete \(recent)")
                                        }
                                        .padding(.leading, 11)
                                        .padding(.trailing, 6)
                                        .padding(.vertical, 8)
                                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .contextMenu {
                                            Button {
                                                queryText = recent
                                            } label: {
                                                Label("Edit in Input", systemImage: "pencil")
                                            }
                                            Button(role: .destructive) {
                                                vm.recentAIPrompts.removeAll { $0 == recent }
                                            } label: {
                                                Label("Delete", systemImage: "trash")
                                            }
                                        }
                                    }
                                }

                                Text("Try an example")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 4)

                                exampleButtonsList
                            }
                            .padding(.top, 8)
                        } else {
                            ForEach(vm.aiResponses) { res in
                                responseCard(res)
                            }

                            DisclosureGroup(isExpanded: $showExamplesExpanded) {
                                VStack(spacing: 8) {
                                    exampleButtonsList
                                }
                                .padding(.top, 8)
                            } label: {
                                Label("Examples", systemImage: "lightbulb")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .padding(16)
                }

                // Input bar
                HStack(spacing: 8) {
                    TextField("Ask math, units, finance, or RPN…", text: $queryText)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .onSubmit { runQuery() }

                    Button {
                        runQuery()
                    } label: {
                        if isThinking {
                            ProgressView()
                                .frame(width: 34, height: 34)
                        } else {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title2)
                                .foregroundStyle(queryText.trimmingCharacters(in: .whitespaces).isEmpty ? .secondary : Color.accentColor)
                        }
                    }
                    .disabled(isThinking || queryText.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Coral AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 12) {
                        WorkspaceHelpButton(topic: .ai)
                        Button {
                            showingScanner = true
                        } label: {
                            Image(systemName: "camera.viewfinder")
                                .accessibilityLabel("Scan Equation")
                        }
                        if !vm.aiResponses.isEmpty {
                            Button("Clear") { vm.aiResponses.removeAll() }
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showingScanner) {
                MathScannerView(vm: vm)
            }
            #if DEBUG
            .onAppear {
                if DebugDemo.name == "scanner" {
                    showingScanner = true
                }
            }
            #endif
        }
    }

    private var exampleButtonsList: some View {
        ForEach(samplePrompts, id: \.self) { sample in
            Button {
                queryText = sample
                showExamplesExpanded = false
                runQuery()
            } label: {
                HStack {
                    Text(sample)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "arrow.up.left")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(11)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private func responseCard(_ res: AIQueryResponse) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(res.prompt)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    queryText = res.prompt
                } label: {
                    Label("Edit", systemImage: "pencil")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            }

            if let formatted = res.formattedResult {
                HStack(alignment: .center) {
                    MathPrettyView(
                        text: formatted,
                        fontSize: 26,
                        weight: .semibold,
                        color: .primary
                    )
                    Spacer()
                    if let val = res.verifiedValue {
                        Button("Push to X") {
                            vm.perform(.pushValue(val))
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
            }

            // Apple Intelligence chooses the method and can get it wrong; Coral only guarantees the arithmetic.
            // Show the expression so the method can be checked.
            if res.usedAppleIntelligence, let expr = res.expression, res.formattedResult != nil {
                VStack(alignment: .leading, spacing: 2) {
                    Text("METHOD (APPLE INTELLIGENCE) · CHECK IT")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text(expr)
                        .font(.system(size: 12.5, design: .monospaced))
                        .textSelection(.enabled)
                }
            }

            if !res.rpnSteps.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("RPN KEYSTROKES")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(CoralTheme.shiftAmber)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(Array(res.rpnSteps.enumerated()), id: \.offset) { idx, step in
                                if idx > 0 {
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.tertiary)
                                }
                                Text(step)
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                            }
                        }
                    }
                }
            }

            Text(res.explanation)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func runQuery() {
        let q = queryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        vm.recordAIPrompt(q)
        queryText = ""
        isThinking = true
        Task {
            let reply = await CoralAIService.shared.solveNaturalLanguage(q, engine: vm.engine)
            await MainActor.run {
                vm.aiResponses.insert(reply, at: 0)
                isThinking = false
            }
        }
    }
}
