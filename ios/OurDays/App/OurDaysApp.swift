import SwiftUI

@main
struct OurDaysApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var container = AppContainer.makeDefault()
    @State private var themeStore = ThemeStore()

    var body: some Scene {
        WindowGroup {
            RootView(container: container)
                .environment(themeStore)
                .environment(\.palette, themeStore.palette)
                .preferredColorScheme(themeStore.colorScheme)
                .tint(themeStore.palette.action)
                .animation(Motion.themeChange, value: themeStore.themeID)
        }
    }
}
