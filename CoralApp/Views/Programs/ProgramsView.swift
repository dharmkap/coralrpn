import SwiftUI
import CoralMath
import CoralEngine

struct ProgramsView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var tab = 0
    @State private var newName = ""
    @State private var newParams = "x"
    @State private var newBody = ""
    @State private var testArgs = "3, 4"
    @State private var runResult = ""
    @State private var newMacroName = ""
    @State private var macroStatusMessage = ""
    @State private var aiPrompt = ""
    @State private var aiSummary = ""
    @State private var isGeneratingAI = false
    @State private var showingImporter = false
    @State private var importMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Kind", selection: $tab) {
                    Text("Formulas & Scripts").tag(0)
                    Text("RPN Keystroke").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if tab == 0 {
                    formulasTab
                } else {
                    keystrokeTab
                }
            }
            .navigationTitle("Programs & Formulas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 12) {
                        WorkspaceHelpButton(topic: .programs)
                        Menu {
                            ShareLink(item: CoralBackup(formulas: vm.engine.userFormulas, programs: vm.engine.keystrokePrograms),
                                      preview: SharePreview("Coral Formulas & Programs")) {
                                Label("Export Formulas & Programs", systemImage: "square.and.arrow.up")
                            }
                            Button {
                                showingImporter = true
                            } label: {
                                Label("Import…", systemImage: "square.and.arrow.down")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .accessibilityLabel("Share or Import")
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
                importMessage = importBackup(result)
            }
            .alert("Import", isPresented: Binding(get: { importMessage != nil }, set: { if !$0 { importMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(importMessage ?? "")
            }
            #if DEBUG
            .onAppear {
                if DebugDemo.name == "programs_macros" {
                    tab = 1
                } else if DebugDemo.name == "programs_formulas" {
                    tab = 0
                }
            }
            #endif
        }
    }

    private var formulasTab: some View {
        List {
            Section("Saved Formulas & Scripts") {
                ForEach(vm.engine.userFormulas) { formula in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(formula.signature)
                                .font(.system(.headline, design: .monospaced))
                                .foregroundStyle(Color.accentColor)
                            Spacer()
                            Button("Run (Stack)") {
                                let res = vm.engine.runFormula(formula)
                                runResult = "\(formula.name) → \(vm.engine.format(res))"
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                        Text(formula.body)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
                .onDelete {
                    let ids = Set($0.map { vm.engine.userFormulas[$0].id })
                    vm.engine.userFormulas.remove(atOffsets: $0)
                    CoralPersistenceController.shared.deleteFormulas(ids: ids)
                }
            }

            if !runResult.isEmpty {
                Section("Last Run") {
                    Text(runResult)
                        .font(.system(.body, design: .monospaced))
                }
            }

            Section("New Formula / Script") {
                HStack(spacing: 8) {
                    TextField("Describe formula (e.g. cylinder volume, BMI)", text: $aiPrompt)
                    Button {
                        generateFormulaWithAI()
                    } label: {
                        if isGeneratingAI {
                            ProgressView()
                        } else {
                            Label("AI", systemImage: "sparkles")
                                .font(.caption.weight(.semibold))
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(isGeneratingAI || aiPrompt.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                if !aiSummary.isEmpty {
                    Text(aiSummary)
                        .font(.caption)
                        .foregroundStyle(Color.accentColor)
                }

                TextField("Name (e.g. area)", text: $newName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Parameters (e.g. a, b)", text: $newParams)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextEditor(text: $newBody)
                    .font(.system(.body, design: .monospaced))
                    .frame(minHeight: 80)
                    .overlay(alignment: .topLeading) {
                        if newBody.isEmpty {
                            Text("Expression or script (let / if / while / return)")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 4)
                                .allowsHitTesting(false)
                        }
                    }
                Button("Save Formula") {
                    let cleanName = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let params = newParams.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    guard !cleanName.isEmpty, !newBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                    vm.engine.userFormulas.append(UserFormula(name: cleanName, parameters: params, body: newBody))
                    CoralPersistenceController.shared.saveFormulas(vm.engine.userFormulas)
                    newName = ""; newParams = "x"; newBody = ""
                }
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || newBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var keystrokeTab: some View {
        List {
            Section("Record New Keystroke Macro") {
                TextField("Macro name or AI description (e.g. Cylinder Volume)", text: $newMacroName)
                HStack(spacing: 12) {
                    Button {
                        let name = newMacroName
                        newMacroName = ""
                        vm.startMacroRecording(name: name)
                        dismiss()
                    } label: {
                        Label("Record Live", systemImage: "record.circle.fill")
                            .foregroundStyle(.red)
                    }
                    Spacer()
                    Button {
                        generateMacroWithAI()
                    } label: {
                        Label("Generate with AI", systemImage: "sparkles")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(isGeneratingAI || newMacroName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if !macroStatusMessage.isEmpty {
                    Text(macroStatusMessage)
                        .font(.caption)
                        .foregroundStyle(Color.accentColor)
                }
            }

            Section("Saved Keystroke Programs") {
                ForEach(vm.engine.keystrokePrograms) { prog in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(prog.name)
                                .font(.headline)
                            Spacer()
                            Button("XEQ") {
                                vm.engine.runKeystrokeProgram(prog)
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                        Text(prog.steps.enumerated().map { String(format: "%02d %@", $0.offset + 1, $0.element.description) }.joined(separator: "  ·  "))
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
                .onDelete { offsets in
                    let ids = Set(offsets.map { vm.engine.keystrokePrograms[$0].id })
                    vm.engine.keystrokePrograms.remove(atOffsets: offsets)
                    CoralPersistenceController.shared.deletePrograms(ids: ids)
                }
            }
        }
    }

    private func importBackup(_ result: Result<URL, Error>) -> String {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > CoralBackup.maxImportBytes {
                throw CoralBackup.ImportError.tooLarge
            }
            let backup = try CoralBackup.decode(Data(contentsOf: url))
            let (added, skipped) = backup.merged(into: &vm.engine.userFormulas, &vm.engine.keystrokePrograms)
            CoralPersistenceController.shared.saveFormulas(vm.engine.userFormulas)
            CoralPersistenceController.shared.saveKeystrokePrograms(vm.engine.keystrokePrograms)
            return skipped == 0 ? "Imported \(added) item\(added == 1 ? "" : "s")."
                : "Imported \(added), skipped \(skipped) already in Coral."
        } catch {
            return error.localizedDescription
        }
    }

    private func generateFormulaWithAI() {
        let prompt = aiPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        isGeneratingAI = true
        Task {
            let gen = await CoralAIService.shared.generateFormulaOrMacro(from: prompt)
            await MainActor.run {
                newName = gen.name
                newParams = gen.parameters.joined(separator: ", ")
                newBody = gen.formulaBody
                aiSummary = gen.summary
                isGeneratingAI = false
            }
        }
    }

    private func generateMacroWithAI() {
        let prompt = newMacroName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        isGeneratingAI = true
        macroStatusMessage = ""
        Task {
            let gen = await CoralAIService.shared.generateFormulaOrMacro(from: prompt)
            await MainActor.run {
                if gen.isStarterTemplate {
                    macroStatusMessage = "No macro template matches \"\(prompt)\". Try compound interest, cylinder or sphere volume, Celsius ↔ Fahrenheit, BMI, or kinetic energy, or use Record Live."
                } else if gen.rpnSteps.isEmpty {
                    let formula = UserFormula(name: gen.name, parameters: gen.parameters, body: gen.formulaBody)
                    vm.engine.userFormulas.append(formula)
                    CoralPersistenceController.shared.saveFormulas(vm.engine.userFormulas)
                    macroStatusMessage = "Saved \"\(gen.name)\" in Formulas & Scripts. Custom keystroke macros must be recorded with Record Live."
                } else {
                    let prog = KeystrokeProgram(name: gen.name, steps: gen.rpnSteps)
                    vm.engine.keystrokePrograms.append(prog)
                    CoralPersistenceController.shared.saveKeystrokePrograms(vm.engine.keystrokePrograms)
                    macroStatusMessage = gen.summary
                }
                newMacroName = ""
                isGeneratingAI = false
            }
        }
    }
}
