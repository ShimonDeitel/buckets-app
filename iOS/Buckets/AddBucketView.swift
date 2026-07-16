import SwiftUI

/// Create a new bucket (or edit an existing one when `editing` is provided).
struct AddBucketView: View {
    @EnvironmentObject var appModel: AppModel
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    /// When set, the sheet edits this bucket instead of creating a new one.
    var editing: Bucket? = nil

    @State private var name = ""
    @State private var icon = BucketIcon.banknote.symbol
    @State private var targetText = ""
    @State private var recurringText = ""
    @State private var autoRoll = false
    @State private var showPaywall = false

    private var target: Double { Double(targetText.filter { $0.isNumber || $0 == "." }) ?? 0 }
    private var recurring: Double { Double(recurringText.filter { $0.isNumber || $0 == "." }) ?? 0 }

    private var isEditing: Bool { editing != nil }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                if !isEditing { startersSection }
                detailsSection
                iconSection
                planSection
                if isEditing { deleteSection }
            }
            .navigationTitle(isEditing ? "Edit Bucket" : "New Bucket")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                        .accessibilityIdentifier("save-bucket")
                }
            }
            .tint(Color.bkAccent)
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .onAppear(perform: prime)
        }
    }

    // MARK: Sections

    private var startersSection: some View {
        Section("Quick start") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(appModel.starters) { t in
                        Button {
                            Haptics.tap()
                            name = t.name
                            icon = t.icon
                            targetText = numberString(t.target)
                            recurringText = numberString(t.recurring)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: t.icon)
                                Text(t.name)
                            }
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Color.bkField, in: Capsule())
                            .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
        }
    }

    private var detailsSection: some View {
        Section("Name") {
            TextField("e.g. Vacation", text: $name)
                .accessibilityIdentifier("bucket-name")
        }
    }

    private var iconSection: some View {
        Section("Icon") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                ForEach(BucketIcon.symbols, id: \.self) { symbol in
                    Button {
                        Haptics.tap(); icon = symbol
                    } label: {
                        Image(systemName: symbol)
                            .font(.system(size: 20, weight: .semibold))
                            .frame(width: 40, height: 40)
                            .foregroundStyle(icon == symbol ? .white : Color.bkAccent)
                            .background(
                                icon == symbol ? Color.bkAccent : Color.bkAccent.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var planSection: some View {
        Section {
            HStack {
                Text("Target")
                Spacer()
                TextField("0", text: $targetText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("bucket-target")
            }
            HStack {
                Text("Set aside each \(appModel.rollPeriod.perPeriodNoun)")
                Spacer()
                TextField("0", text: $recurringText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityIdentifier("bucket-recurring")
            }
            autoRollRow
        } header: {
            Text("Plan")
        } footer: {
            if let periods = Funding.periodsToTarget(balance: 0, target: target, recurring: recurring) {
                Text("About \(periods) \(periods == 1 ? appModel.rollPeriod.perPeriodNoun : appModel.rollPeriod.perPeriodNoun + "s") to reach \(money(target)).")
            } else if target == 0 {
                Text("Leave the target at 0 for an open-ended fund.")
            }
        }
    }

    @ViewBuilder
    private var autoRollRow: some View {
        if store.isPro {
            Toggle("Auto-roll each \(appModel.rollPeriod.perPeriodNoun)", isOn: $autoRoll)
        } else {
            Button {
                Haptics.tap(); showPaywall = true
            } label: {
                HStack {
                    Label("Auto-roll deposits", systemImage: "arrow.triangle.2.circlepath")
                    Spacer()
                    Image(systemName: "lock.fill").font(.caption).foregroundStyle(.secondary)
                }
            }
            .tint(.primary)
        }
    }

    private var deleteSection: some View {
        Section {
            Button("Delete Bucket", role: .destructive) {
                if let b = editing { appModel.deleteBucket(b) }
                dismiss()
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Actions

    private func prime() {
        guard let b = editing else { return }
        name = b.name
        icon = b.iconName
        targetText = b.target > 0 ? numberString(b.target) : ""
        recurringText = b.recurringAmount > 0 ? numberString(b.recurringAmount) : ""
        autoRoll = b.autoRoll
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let b = editing {
            appModel.updateBucket(b, name: trimmed, iconName: icon, target: target,
                                  recurringAmount: recurring, autoRoll: autoRoll, isPro: store.isPro)
        } else {
            _ = appModel.addBucket(name: trimmed, iconName: icon, target: target,
                                   recurringAmount: recurring, autoRoll: autoRoll, isPro: store.isPro)
        }
        Haptics.success()
        dismiss()
    }

    private func numberString(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(value)
    }
}
