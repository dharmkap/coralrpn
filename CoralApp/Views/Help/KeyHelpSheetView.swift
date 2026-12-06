import SwiftUI
import CoralEngine

struct KeyHelpSheetView: View {
    let entry: KeyHelpEntry
    let currentMode: InputMode
    let onOpenQuickGuide: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    functionCard(detail: entry.primary, isSecondary: false)

                    if let secondary = entry.secondary {
                        functionCard(detail: secondary, isSecondary: true)
                    }

                    // Tip footer
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .font(.caption)
                            .foregroundStyle(CoralTheme.shiftAmber)
                            .padding(.top, 2)
                        Text("Tip: Trigger any amber **2nd** function by tapping **2nd** first, or by **pressing and holding** the key directly.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CoralTheme.shiftAmberFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .navigationTitle("Key Reference")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Quick Guide") {
                        dismiss()
                        onOpenQuickGuide()
                    }
                    .font(.subheadline)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func functionCard(detail: FunctionHelpDetail, isSecondary: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                // Keycap badge
                Text(detail.label)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(isSecondary ? Color(red: 0.14, green: 0.08, blue: 0.01) : .white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        isSecondary
                            ? AnyShapeStyle(LinearGradient(colors: [CoralTheme.shiftCapTop, CoralTheme.shiftCapMid], startPoint: .top, endPoint: .bottom))
                            : AnyShapeStyle(Color.accentColor),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text(isSecondary ? "2ND FUNCTION (AMBER)" : "PRIMARY FUNCTION")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(isSecondary ? CoralTheme.shiftAmber : .secondary)
                    Text(detail.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                }

                Spacer(minLength: 0)
            }

            Text(detail.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                usageRow(
                    tag: "RPN",
                    text: detail.rpnUsage,
                    emphasized: currentMode == .rpn
                )
                usageRow(
                    tag: "ALG",
                    text: detail.algUsage,
                    emphasized: currentMode == .algebraic
                )
                usageRow(
                    tag: "EX",
                    text: detail.example,
                    emphasized: false
                )
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    isSecondary ? CoralTheme.shiftAmber.opacity(0.45) : Color(.separator).opacity(0.35),
                    lineWidth: isSecondary ? 1 : 0.5
                )
        )
    }

    private func usageRow(tag: String, text: String, emphasized: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(tag)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(emphasized ? Color.accentColor : .secondary)
                .frame(width: 28, alignment: .leading)
            Text(text)
                .font(.system(size: 12.5, weight: emphasized ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(emphasized ? .primary : .secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
