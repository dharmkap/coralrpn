import SwiftUI
import CoralMath
import CoralEngine

struct SettingsView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss
    @AppStorage(CoralPersistenceController.iCloudSyncKey) private var iCloudSync = false

    private var iCloudSyncFooter: String {
        let active = CoralPersistenceController.shared.isCloudSyncActive
        let base = "Syncs history, variables, formulas, and programs through your private iCloud account. Only you can read it; calculations still run on this device."
        if iCloudSync == active { return base + (active ? " Sync is on." : "") }
        return base + " Takes effect the next time Coral opens."
    }
    @State private var showingResetConfirmation = false
    @State private var showingAbout = false
    @AppStorage("coral.hideWelcomeSplash") private var hideWelcomeSplash: Bool = false

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var appBuild: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $vm.appearanceMode) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("LCD Tint", selection: $vm.lcdTint) {
                        ForEach(LCDTintStyle.allCases) { tint in
                            Text(tint.rawValue).tag(tint)
                        }
                    }
                    .pickerStyle(.segmented)

                    Stepper(
                        "Register Font Size: \(Int(vm.registerFontSize)) pt",
                        value: $vm.registerFontSize,
                        in: CalculatorViewModel.registerFontRange,
                        step: 2
                    )
                }

                Section("Startup Mode") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Choose which mode Coral RPN opens in on launch. You can still switch between RPN and ALG anytime from the top bar.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        Picker("Default Startup Mode", selection: $vm.defaultInputMode) {
                            ForEach(InputMode.allCases, id: \.self) { mode in
                                Text(mode == .rpn ? "RPN" : "Algebraic (ALG)").tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 2)
                }

                if vm.defaultInputMode == .rpn {
                    Section("RPN Stack Model") {
                        ForEach(RPNStackMode.allCases, id: \.self) { mode in
                            Button {
                                vm.setStackMode(mode)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(mode.rawValue)
                                            .foregroundStyle(.primary)
                                        Text(mode == .classic4 ? "X, Y, Z, T registers with T-replication" : "Scrollable L1…Ln unlimited depth")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if vm.engine.rpn.mode == mode {
                                        Image(systemName: "checkmark")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section("Math & Display") {
                    Picker("Angle Unit", selection: $vm.engine.angleMode) {
                        ForEach(AngleMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Number Format", selection: $vm.formatKind) {
                        ForEach(CalculatorViewModel.FormatKind.allCases, id: \.self) { kind in
                            Text(kind.rawValue).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)

                    if vm.formatKind != .normal {
                        Stepper("Decimal Places: \(vm.fixedPlaces)", value: $vm.fixedPlaces, in: 0...12)
                            .onChange(of: vm.fixedPlaces) { vm.syncDisplayFormat() }
                    }

                    Toggle("Prefer Exact Symbolic Display (S↔D)", isOn: $vm.engine.preferExact)
                    Toggle("Thousands Separator", isOn: $vm.engine.useThousandsSeparator)
                    Toggle("SI Prefixes in ENG Mode (k, M, µ, n)", isOn: $vm.engine.useSIPrefixes)
                }

                Section("Feedback") {
                    Toggle("Haptic Feedback", isOn: $vm.hapticsEnabled)
                    Toggle("Key-Click Sound", isOn: $vm.soundEnabled)
                }

                Section {
                    Toggle("iCloud Sync", isOn: $iCloudSync)
                } header: {
                    Text("Sync")
                } footer: {
                    Text(iCloudSyncFooter)
                }

                Section("About") {
                    Toggle(
                        "Show Splash Screen on Launch",
                        isOn: Binding(
                            get: { !hideWelcomeSplash },
                            set: { hideWelcomeSplash = !$0 }
                        )
                    )

                    Button {
                        showingAbout = true
                    } label: {
                        HStack {
                            Label("About Coral RPN", systemImage: "info.circle")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("v\(appVersion)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                Section {
                    Button(role: .destructive) {
                        showingResetConfirmation = true
                    } label: {
                        HStack {
                            Spacer()
                            Label("Reset Settings to Defaults", systemImage: "arrow.counterclockwise")
                            Spacer()
                        }
                    }
                }
            }
            .confirmationDialog(
                "Reset all settings to their default values?",
                isPresented: $showingResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset to Defaults", role: .destructive) {
                    vm.resetToDefaults()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This restores theme, LCD tint, font sizes, stack model, angle unit, and display formatting. Your saved variables, formulas, and history will not be deleted.")
            }
            .sheet(isPresented: $showingAbout) {
                AboutCoralView(version: appVersion, build: appBuild)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct AboutCoralView: View {
    let version: String
    let build: String
    @Environment(\.dismiss) private var dismiss

    private var appName: String {
        Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String ?? "Coral RPN"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        Image("CoralLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 76, height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .shadow(color: .black.opacity(0.18), radius: 6, y: 3)

                        Text(appName)
                            .font(.title2.weight(.bold))

                        Text("Scientific RPN & Algebraic Calculator")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        VStack(spacing: 4) {
                            Text("Version \(version)")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(.quaternary, in: Capsule())

                            Text("Build \(build)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }

                Section("Precision Engine") {
                    LabeledContent("Arithmetic", value: "38-Digit Decimal + Exact Symbolic")
                    LabeledContent("Input Modes", value: "4-Level / Unlimited RPN & Algebraic")
                    LabeledContent("Capabilities", value: "Complex, Base-N, Units, Matrix, Stats, Graph, TVM, Macros")
                    LabeledContent("AI Assistant", value: "On-Device Solver & Camera Scanner")
                }

                Section("Privacy") {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("100% On-Device & Private", systemImage: "lock.shield.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                        Text("All calculations, equation scanning, and AI assistance run locally on your device. Coral RPN collects zero analytics, zero telemetry, and displays no ads.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
