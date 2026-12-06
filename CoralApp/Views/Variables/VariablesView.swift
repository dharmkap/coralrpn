import SwiftUI
import CoralEngine

struct VariablesView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var newVarName = ""

    private var sortedKeys: [String] {
        vm.engine.variables.keys.sorted()
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Store Current Value (\(vm.engine.format(vm.engine.currentValue)))") {
                    HStack {
                        TextField("Variable name (e.g. mass, v0)", text: $newVarName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Store") {
                            let clean = newVarName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !clean.isEmpty else { return }
                            vm.perform(.storeVariable(clean))
                            newVarName = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(newVarName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section("Stored Variables & Registers") {
                    if sortedKeys.isEmpty {
                        Text("No variables stored yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(sortedKeys, id: \.self) { key in
                            if let val = vm.engine.variables[key] {
                                Button {
                                    vm.perform(.recallVariable(key))
                                    dismiss()
                                } label: {
                                    HStack {
                                        Text(key)
                                            .font(.system(.headline, design: .monospaced))
                                            .foregroundStyle(Color.accentColor)
                                        Spacer()
                                        Text(vm.engine.format(val))
                                            .font(.system(.body, design: .monospaced))
                                            .foregroundStyle(.primary)
                                    }
                                }
                                .swipeActions {
                                    Button("Delete", role: .destructive) {
                                        vm.perform(.memoryClear(key))
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Variables")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
