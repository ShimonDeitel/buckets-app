import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var appModel: AppModel
    @AppStorage("buckets.theme") private var themeRaw = AppTheme.system.rawValue

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .system }

    var body: some View {
        HomeView()
            .preferredColorScheme(theme.colorScheme)
            .onAppear {
                // PRO: apply any due auto-roll once per launch.
                _ = appModel.applyAutoRollIfDue(isPro: store.isPro)
            }
            .onChange(of: store.isPro) { _, isPro in
                _ = appModel.applyAutoRollIfDue(isPro: isPro)
            }
    }
}
