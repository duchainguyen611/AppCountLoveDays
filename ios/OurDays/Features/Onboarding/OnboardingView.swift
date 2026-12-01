import SwiftUI

/// 3 pages, swipe, page indicator, skip (spec §5.1). Asks for no permissions.
struct OnboardingView: View {
    let onFinish: () -> Void
    @Environment(\.palette) private var palette
    @State private var page = 0

    private struct Page {
        let systemImage: String
        let title: LocalizedStringKey
        let message: LocalizedStringKey
    }

    private let pages = [
        Page(systemImage: "heart.text.square.fill", title: "onboarding.1.title", message: "onboarding.1.message"),
        Page(systemImage: "photo.stack.fill", title: "onboarding.2.title", message: "onboarding.2.message"),
        Page(systemImage: "person.2.fill", title: "onboarding.3.title", message: "onboarding.3.message"),
    ]

    var body: some View {
        VStack(spacing: Spacing.lg) {
            HStack {
                Spacer()
                Button("onboarding.skip", action: onFinish)
                    .frame(minHeight: Metrics.minTouch)
                    .accessibilityIdentifier("onboarding.skip")
            }
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    let item = pages[index]
                    VStack(spacing: Spacing.lg) {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 88))
                            .foregroundStyle(palette.accent)
                            .accessibilityHidden(true)
                        Text(item.title)
                            .font(.odEmotionalTitle)
                            .foregroundStyle(palette.textPrimary)
                            .multilineTextAlignment(.center)
                        Text(item.message)
                            .font(.odBody)
                            .foregroundStyle(palette.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, Spacing.lg)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button(page == pages.count - 1 ? LocalizedStringKey("onboarding.start") : LocalizedStringKey("common.continue")) {
                if page < pages.count - 1 {
                    withAnimation { page += 1 }
                } else {
                    onFinish()
                }
            }
            .buttonStyle(.odPrimary)
        }
        .padding(Spacing.screen)
        .odScreenBackground()
    }
}

#Preview { OnboardingView {} }
