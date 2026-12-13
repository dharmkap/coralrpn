import SwiftUI

struct WelcomeSplashView: View {
    @Binding var hideOnFutureLaunches: Bool
    let onContinue: () -> Void

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 22) {
                    // Brand header
                    VStack(spacing: 10) {
                        Image("CoralLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 84, height: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .shadow(color: .black.opacity(0.22), radius: 10, y: 5)

                        Text("Welcome to Coral RPN")
                            .font(.title.weight(.bold))
                            .multilineTextAlignment(.center)

                        Text("Precision RPN & Algebraic Scientific Calculator · v\(appVersion)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 28)

                    // Quick feature highlights
                    VStack(alignment: .leading, spacing: 14) {
                        featureRow(
                            icon: "square.stack.3d.up.fill",
                            color: .orange,
                            title: "Classic RPN & Algebraic",
                            detail: "Switch seamlessly between 4-level / unlimited RPN and Algebraic modes with live X ↔ ANS carry-over."
                        )
                        featureRow(
                            icon: "function",
                            color: .teal,
                            title: "38-Digit Exact Symbolic Engine",
                            detail: "Exact fractions, radicals, and π combinations (e.g. (15π + 8)/10) with instant S↔D toggling."
                        )
                        featureRow(
                            icon: "hand.tap.fill",
                            color: .blue,
                            title: "Long-Press Shifted Keys & ? Help",
                            detail: "Press and hold any key to trigger its amber function directly, or tap ? in the top bar to inspect any key."
                        )
                        featureRow(
                            icon: "sparkles",
                            color: .purple,
                            title: "100% On-Device AI & Workspaces",
                            detail: "Long-press 2nd for the AI Solver & Camera Scanner, or use Graph, Polynomial, Matrix, Units, Stats, Finance, and Macros."
                        )
                    }
                    .padding(16)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 16)
            }

            // Bottom checkbox + Continue button
            VStack(spacing: 14) {
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        hideOnFutureLaunches.toggle()
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: hideOnFutureLaunches ? "checkmark.square.fill" : "square")
                            .font(.title3)
                            .foregroundStyle(hideOnFutureLaunches ? Color.accentColor : .secondary)
                        Text("Don't show this splash screen again")
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    onContinue()
                } label: {
                    Text("Get Started")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 22)
            .background(Color(.systemGroupedBackground))
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }

    private func featureRow(icon: String, color: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 28, height: 28)
                .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
