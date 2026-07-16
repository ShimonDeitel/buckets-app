import SwiftUI
import SwiftData

struct HomeView: View {
    @EnvironmentObject var appModel: AppModel
    @EnvironmentObject var store: Store

    @Query(sort: [SortDescriptor(\Bucket.sortIndex), SortDescriptor(\Bucket.createdAt)])
    private var buckets: [Bucket]

    @State private var showAdd = false
    @State private var showSettings = false
    @State private var showPaywall = false

    private var totalSaved: Double { buckets.reduce(0) { $0 + $1.balance } }
    private var totalTarget: Double { buckets.reduce(0) { $0 + $1.target } }

    var body: some View {
        NavigationStack {
            ZStack {
                BucketsBackground()
                Group {
                    if buckets.isEmpty {
                        emptyState
                    } else {
                        list
                    }
                }
            }
            .navigationTitle("Buckets")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Haptics.tap(); showSettings = true
                    } label: { Image(systemName: "gearshape.fill") }
                        .tint(.primary)
                        .accessibilityIdentifier("open-settings")
                        .accessibilityLabel("Settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Haptics.tap(); attemptAdd()
                    } label: { Image(systemName: "plus") }
                        .tint(Color.bkAccent)
                        .accessibilityIdentifier("add-bucket")
                        .accessibilityLabel("Add bucket")
                }
            }
            .sheet(isPresented: $showAdd) { AddBucketView() }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
        .tint(Color.bkAccent)
    }

    // MARK: List

    private var list: some View {
        ScrollView {
            VStack(spacing: 14) {
                summaryCard
                ForEach(buckets) { bucket in
                    NavigationLink {
                        BucketDetailView(bucket: bucket)
                    } label: {
                        BucketRow(bucket: bucket)
                    }
                    .buttonStyle(.plain)
                }
                if !store.isPro {
                    freeLimitFooter
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 28)
        }
    }

    private var summaryCard: some View {
        HStack(spacing: 12) {
            MetricTile(value: money(totalSaved), label: "Saved")
            MetricTile(value: money(totalTarget), label: "All targets")
            MetricTile(value: "\(buckets.count)", label: buckets.count == 1 ? "Bucket" : "Buckets")
        }
    }

    private var freeLimitFooter: some View {
        Button {
            Haptics.tap(); showPaywall = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                Text("\(buckets.count) of \(AppModel.freeBucketLimit) free buckets · Unlock unlimited")
                    .font(.footnote.weight(.medium))
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption2)
            }
            .foregroundStyle(Color.bkAccent)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color.bkAccent.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle().fill(Color.bkAccent.opacity(0.10)).frame(width: 130, height: 130)
                Image(systemName: "bucket.fill")
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(Color.bkAccent)
            }
            VStack(spacing: 8) {
                Text("Start your first bucket")
                    .font(.title2.weight(.bold))
                Text("Name a goal, set a target, and set aside a little at a time.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button {
                Haptics.tap(); attemptAdd()
            } label: {
                Text("New bucket").frame(maxWidth: 220).padding(.vertical, 4)
            }
            .prominentButton()
            .accessibilityIdentifier("empty-add-bucket")
        }
        .padding(.horizontal, 32)
    }

    // MARK: Actions

    private func attemptAdd() {
        if appModel.canAddBucket(isPro: store.isPro) {
            showAdd = true
        } else {
            showPaywall = true
        }
    }
}

/// One bucket card on Home: icon, name, money saved/target and a progress bar.
struct BucketRow: View {
    let bucket: Bucket

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.bkAccent.opacity(0.12))
                        .frame(width: 44, height: 44)
                    Image(systemName: bucket.iconName)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.bkAccent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(bucket.name.isEmpty ? "Bucket" : bucket.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    if bucket.target > 0 {
                        Text("\(money(bucket.balance)) of \(money(bucket.target))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("\(money(bucket.balance)) saved")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if bucket.isFunded {
                    MilestoneBadge(milestone: 100)
                } else if bucket.target > 0 {
                    Text(percentLabel(bucket.fraction))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.bkAccent)
                }
            }
            if bucket.target > 0 {
                ProgressBar(fraction: bucket.fraction)
            }
        }
        .padding(16)
        .background(Color.bkCard, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
