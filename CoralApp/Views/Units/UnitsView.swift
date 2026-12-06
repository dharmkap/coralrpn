import SwiftUI
import CoralMath
import CoralEngine

struct UnitsView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0
    @State private var searchText = ""
    @State private var selectedCategory: UnitCategory = .length
    @State private var quickInputText = "1"
    @State private var fromUnitSymbol = "km"
    @State private var toUnitSymbol = "mi"

    private var filteredUnits: [UnitDefinition] {
        if !searchText.isEmpty {
            return UnitCatalog.allUnits.filter {
                $0.name.localizedCaseInsensitiveContains(searchText) ||
                $0.symbol.localizedCaseInsensitiveContains(searchText)
            }
        }
        return UnitCatalog.allUnits.filter { $0.category == selectedCategory }
    }

    private var filteredConstants: [PhysicalConstant] {
        if searchText.isEmpty { return UnitCatalog.physicalConstants }
        return UnitCatalog.physicalConstants.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.symbol.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Section", selection: $tab) {
                    Text("Units").tag(0)
                    Text("Constants").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if tab == 0 {
                    unitsTab
                } else {
                    constantsTab
                }
            }
            .onAppear {
                if let dec = vm.engine.currentValue.decimalValue, !dec.isZero {
                    quickInputText = dec.description
                }
                syncQuickUnits(for: selectedCategory)
            }
            .onChange(of: selectedCategory) { _, newCat in
                syncQuickUnits(for: newCat)
            }
            .searchable(text: $searchText, prompt: tab == 0 ? "Search units" : "Search constants")
            .navigationTitle("Units & Constants")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    WorkspaceHelpButton(topic: .units)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var unitsTab: some View {
        VStack(spacing: 0) {
            if searchText.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(UnitCategory.allCases, id: \.self) { cat in
                            Button {
                                selectedCategory = cat
                            } label: {
                                Text(cat.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        selectedCategory == cat ? Color.accentColor : Color(.secondarySystemFill),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(selectedCategory == cat ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                }

                quickConverterCard
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }

            List(filteredUnits) { unit in
                Button {
                    vm.perform(.applyUnit(unit.symbol))
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(unit.name)
                                .foregroundStyle(.primary)
                            Text(unit.category.rawValue)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(unit.symbol)
                            .font(.system(.headline, design: .monospaced))
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
        }
    }

    private func syncQuickUnits(for category: UnitCategory) {
        let catUnits = UnitCatalog.allUnits.filter { $0.category == category }
        if let first = catUnits.first {
            fromUnitSymbol = first.symbol
            toUnitSymbol = (catUnits.count > 1 ? catUnits[1] : first).symbol
        }
    }

    private var quickConvertedQuantity: UnitQuantity? {
        guard let val = BigDecimal(quickInputText.trimmingCharacters(in: .whitespaces)),
              let fromUnit = UnitCatalog.unit(symbol: fromUnitSymbol),
              let toUnit = UnitCatalog.unit(symbol: toUnitSymbol) else {
            return nil
        }
        return UnitQuantity(value: val, unit: fromUnit).converted(to: toUnit)
    }

    private var quickConverterCard: some View {
        let catUnits = UnitCatalog.allUnits.filter { $0.category == selectedCategory }
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField("Value", text: $quickInputText)
                    .keyboardType(.decimalPad)
                    .font(.system(.body, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .frame(maxWidth: 110)

                Picker("From", selection: $fromUnitSymbol) {
                    ForEach(catUnits) { u in
                        Text(u.symbol).tag(u.symbol)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)

                Button {
                    let tmp = fromUnitSymbol
                    fromUnitSymbol = toUnitSymbol
                    toUnitSymbol = tmp
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)

                Picker("To", selection: $toUnitSymbol) {
                    ForEach(catUnits) { u in
                        Text(u.symbol).tag(u.symbol)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)

                Spacer(minLength: 0)
            }

            if let converted = quickConvertedQuantity {
                HStack {
                    Text("= \(vm.engine.format(.quantity(converted)))")
                        .font(.system(.headline, design: .monospaced))
                        .foregroundStyle(Color.accentColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer()
                    Button("Push") {
                        vm.perform(.pushValue(.quantity(converted)))
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                }
            }
        }
        .padding(10)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var constantsTab: some View {
        List(filteredConstants) { c in
            Button {
                vm.perform(.pushValue(.quantity(c.quantity)))
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.name)
                            .foregroundStyle(.primary)
                        Text(c.quantity.description)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(c.symbol)
                        .font(.system(.headline, design: .monospaced))
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
    }
}
