import SwiftUI

// MARK: - Currency formatting

/// Formats a Double amount as the user's local currency. Whole amounts drop the decimals
/// for a cleaner read (e.g. "$1,200"); fractional amounts keep cents (e.g. "$1,200.50").
func money(_ amount: Double) -> String {
    let f = NumberFormatter()
    f.numberStyle = .currency
    f.locale = .current
    let isWhole = amount.rounded() == amount
    f.minimumFractionDigits = isWhole ? 0 : 2
    f.maximumFractionDigits = isWhole ? 0 : 2
    return f.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount)
}

/// Whole-percent string, clamped 0...100 for display.
func percentLabel(_ fraction: Double) -> String {
    let clamped = max(0, min(1, fraction))
    return "\(Int((clamped * 100).rounded()))%"
}

// MARK: - Progress bar

/// A flat, rounded progress bar in the single accent color. Fully fills and turns to a
/// "complete" check treatment once the bucket is funded.
struct ProgressBar: View {
    /// 0...1 (may exceed 1 when over-funded; the bar caps visually at full).
    var fraction: Double
    var height: CGFloat = 10

    private var clamped: Double { max(0, min(1, fraction)) }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.bkField)
                Capsule()
                    .fill(Color.bkAccent)
                    .frame(width: max(height, geo.size.width * clamped))
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.25), value: clamped)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue(percentLabel(fraction))
    }
}

// MARK: - Progress ring (used on bucket detail header)

struct ProgressRing: View {
    var fraction: Double
    var size: CGFloat = 120
    var lineWidth: CGFloat = 12

    private var clamped: Double { max(0, min(1, fraction)) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.bkField, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(Color.bkAccent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(percentLabel(fraction))
                    .font(.system(size: size * 0.24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.bkAccent)
            }
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.3), value: clamped)
    }
}

// MARK: - Metric tile

/// A small labelled metric tile.
struct MetricTile: View {
    let value: String
    let label: String
    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(Color.bkAccent)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(Color.bkCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Milestone badge

/// A small pill showing the next/last crossed funding milestone (25/50/75/100%).
struct MilestoneBadge: View {
    let milestone: Int   // 25, 50, 75 or 100
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: milestone >= 100 ? "checkmark.seal.fill" : "flag.fill")
                .font(.caption2.weight(.bold))
            Text(milestone >= 100 ? "Funded" : "\(milestone)%")
                .font(.caption2.weight(.semibold))
        }
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(Color.bkAccent.opacity(0.14), in: Capsule())
        .foregroundStyle(Color.bkAccent)
    }
}

// MARK: - Share sheet

/// Wraps UIActivityViewController so we can share a bucket summary.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
