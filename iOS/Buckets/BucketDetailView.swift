import SwiftUI

struct BucketDetailView: View {
    @EnvironmentObject var appModel: AppModel
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    @Bindable var bucket: Bucket

    @State private var showLog = false
    @State private var showEdit = false
    @State private var showPaywall = false
    @State private var showShare = false
    @State private var celebrate: Int?

    /// Free users see the most recent few ledger entries; Pro sees the full history.
    private static let freeLedgerLimit = 5

    private var ledger: [Deposit] { bucket.sortedDeposits }
    private var visibleLedger: [Deposit] {
        store.isPro ? ledger : Array(ledger.prefix(Self.freeLedgerLimit))
    }
    private var hiddenCount: Int { max(0, ledger.count - visibleLedger.count) }

    var body: some View {
        ZStack {
            BucketsBackground()
            ScrollView {
                VStack(spacing: 18) {
                    headerCard
                    statsRow
                    logButton
                    ledgerSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle(bucket.name.isEmpty ? "Bucket" : bucket.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showEdit = true } label: { Label("Edit", systemImage: "pencil") }
                    Button {
                        if store.isPro { showShare = true } else { showPaywall = true }
                    } label: { Label("Share", systemImage: "square.and.arrow.up") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityIdentifier("bucket-menu")
            }
        }
        .tint(Color.bkAccent)
        .sheet(isPresented: $showLog) {
            LogDepositSheet(bucket: bucket) { crossed in
                if let top = crossed.max() { celebrate = top }
            }
        }
        .sheet(isPresented: $showEdit) { AddBucketView(editing: bucket) }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .sheet(isPresented: $showShare) { ShareSheet(items: [shareText]) }
        .overlay { if let m = celebrate { MilestoneToast(milestone: m) { celebrate = nil } } }
    }

    // MARK: Header

    private var headerCard: some View {
        VStack(spacing: 16) {
            if bucket.target > 0 {
                ProgressRing(fraction: bucket.fraction, size: 132)
            } else {
                ZStack {
                    Circle().fill(Color.bkAccent.opacity(0.10)).frame(width: 132, height: 132)
                    Image(systemName: bucket.iconName)
                        .font(.system(size: 48, weight: .semibold))
                        .foregroundStyle(Color.bkAccent)
                }
            }
            VStack(spacing: 4) {
                Text(money(bucket.balance))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                if bucket.target > 0 {
                    Text(bucket.isFunded
                         ? "Fully funded"
                         : "\(money(bucket.remaining)) to go of \(money(bucket.target))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Open-ended fund").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(Color.bkCard, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var statsRow: some View {
        HStack(spacing: 12) {
            if bucket.recurringAmount > 0 {
                MetricTile(value: money(bucket.recurringAmount),
                           label: "Per \(appModel.rollPeriod.perPeriodNoun)")
            }
            if let periods = Funding.periodsToTarget(balance: bucket.balance,
                                                     target: bucket.target,
                                                     recurring: bucket.recurringAmount) {
                MetricTile(value: "\(periods)", label: "\(appModel.rollPeriod.perPeriodNoun)s left")
            }
            MetricTile(value: "\(ledger.count)", label: ledger.count == 1 ? "Entry" : "Entries")
        }
    }

    private var logButton: some View {
        Button {
            Haptics.tap(); showLog = true
        } label: {
            Label("Log a deposit", systemImage: "plus.circle.fill")
                .frame(maxWidth: .infinity).padding(.vertical, 4)
        }
        .prominentButton()
        .accessibilityIdentifier("log-deposit")
    }

    // MARK: Ledger

    private var ledgerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ledger")
                .font(.headline)
                .padding(.horizontal, 4)

            if ledger.isEmpty {
                Text("No deposits yet. Log your first one above.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color.bkCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(visibleLedger.enumerated()), id: \.element.id) { idx, d in
                        LedgerRow(deposit: d) { appModel.deleteDeposit(d) }
                        if idx < visibleLedger.count - 1 { Divider().padding(.leading, 44) }
                    }
                }
                .background(Color.bkCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                if hiddenCount > 0 {
                    Button {
                        Haptics.tap(); showPaywall = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "lock.fill").font(.caption)
                            Text("\(hiddenCount) more in full history · Buckets Pro")
                                .font(.footnote.weight(.medium))
                        }
                        .foregroundStyle(Color.bkAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var shareText: String {
        if bucket.target > 0 {
            return "\(bucket.name): \(money(bucket.balance)) of \(money(bucket.target)) saved (\(percentLabel(bucket.fraction))). Saving with Buckets."
        }
        return "\(bucket.name): \(money(bucket.balance)) saved. Saving with Buckets."
    }
}

/// A single ledger entry row with swipe-to-delete.
struct LedgerRow: View {
    let deposit: Deposit
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: deposit.isWithdrawal ? "arrow.up.right" : (deposit.isAutoRoll ? "arrow.triangle.2.circlepath" : "arrow.down.left"))
                .font(.footnote.weight(.bold))
                .foregroundStyle(deposit.isWithdrawal ? .secondary : Color.bkAccent)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(deposit.note.isEmpty ? (deposit.isWithdrawal ? "Withdrawal" : "Deposit") : deposit.note)
                    .font(.subheadline.weight(.medium))
                Text(deposit.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text((deposit.isWithdrawal ? "" : "+") + money(deposit.amount))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(deposit.isWithdrawal ? .secondary : .primary)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contextMenu {
            Button("Delete", role: .destructive, action: onDelete)
        }
    }
}

/// Sheet to log a deposit or withdrawal against a bucket.
struct LogDepositSheet: View {
    @EnvironmentObject var appModel: AppModel
    @Environment(\.dismiss) private var dismiss

    let bucket: Bucket
    var onMilestones: ([Int]) -> Void

    @State private var amountText = ""
    @State private var note = ""
    @State private var isWithdrawal = false

    private var amount: Double { Double(amountText.filter { $0.isNumber || $0 == "." }) ?? 0 }
    private var canSave: Bool { amount > 0 }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $isWithdrawal) {
                        Text("Deposit").tag(false)
                        Text("Withdraw").tag(true)
                    }
                    .pickerStyle(.segmented)
                    HStack {
                        Text("Amount")
                        Spacer()
                        TextField("0", text: $amountText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("deposit-amount")
                    }
                    TextField("Note (optional)", text: $note)
                }
                if bucket.recurringAmount > 0, !isWithdrawal {
                    Section {
                        Button("Add planned \(money(bucket.recurringAmount))") {
                            amountText = bucket.recurringAmount.rounded() == bucket.recurringAmount
                                ? String(Int(bucket.recurringAmount)) : String(bucket.recurringAmount)
                        }
                    }
                }
            }
            .navigationTitle(isWithdrawal ? "Withdraw" : "Log Deposit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                        .accessibilityIdentifier("save-deposit")
                }
            }
            .tint(Color.bkAccent)
        }
    }

    private func save() {
        let signed = isWithdrawal ? -amount : amount
        let crossed = appModel.logDeposit(to: bucket, amount: signed, note: note)
        if crossed.isEmpty { Haptics.success() } else { Haptics.milestone() }
        onMilestones(crossed)
        dismiss()
    }
}

/// A lightweight celebratory toast shown when a funding milestone is crossed.
struct MilestoneToast: View {
    let milestone: Int
    let onDone: () -> Void

    var body: some View {
        VStack {
            Spacer()
            HStack(spacing: 10) {
                Image(systemName: milestone >= 100 ? "checkmark.seal.fill" : "flag.checkered")
                    .font(.title3)
                Text(milestone >= 100 ? "Fully funded!" : "\(milestone)% there — keep going!")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20).padding(.vertical, 14)
            .background(Color.bkAccent, in: Capsule())
            .padding(.bottom, 40)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { onDone() }
        }
    }
}
