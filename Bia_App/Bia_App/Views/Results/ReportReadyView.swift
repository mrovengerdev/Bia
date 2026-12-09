import SwiftUI

struct ReportReadyView: View {
    var onComplete: () -> Void

    @Environment(AppStore.self) private var store
    @State private var page = 0

    var body: some View {
        ZStack {
            if page == 0 {
                readyPage
                    .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
            } else {
                researchPage
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .biaScreen()
        .animation(.snappy(duration: 0.35), value: page)
        .interactiveDismissDisabled()
    }

    // MARK: Page 1

    private var findingCount: Int { store.report?.findings.count ?? 0 }
    private var flagCount: Int { store.report?.findings.filter { $0.significance.isActionable }.count ?? 0 }

    private var readyPage: some View {
        VStack(alignment: .leading, spacing: 28) {
            MonoText("Report // complete", size: 10)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 14) {
                    MonoText("Status", size: 10, weight: .bold, color: .biaInk)
                    DisplayText("Report\nready", size: 34)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "checkmark")
                    .font(.system(size: 44, weight: .black))
                    .accessibilityHidden(true)
            }
            .padding(20)
            .background(Color.biaGreen)
            .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1.5))
            .background(Rectangle().fill(Color.biaInk).offset(x: 4, y: 4))
            .padding(.trailing, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Report ready")
            .accessibilityAddTraits(.isHeader)

            Text("Your genome is read. \(findingCount) findings are ready to review.")
                .font(.biaBody(18, .medium))
                .fixedSize(horizontal: false, vertical: true)

            stats

            Spacer(minLength: 0)

            Button {
                page = 1
            } label: {
                HStack {
                    Text("View my results")
                    Spacer()
                    Image(systemName: "arrow.right")
                }
            }
            .buttonStyle(.biaInk)
            .padding(.trailing, 4)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 24)
    }

    private var stats: some View {
        let coverage = Int((store.report?.coverage ?? 0).rounded())
        let variants = store.report?.variantsCalled ?? 0
        return HStack(alignment: .top) {
            stat("\(coverage)×", "Coverage")
            Spacer(minLength: 8)
            stat(variants >= 1_000_000 ? String(format: "%.1fM", Double(variants) / 1_000_000) : variants.formatted(), "Variants")
            Spacer(minLength: 8)
            stat(String(format: "%02d", flagCount), "Flags", trailing: true)
        }
        .padding(16)
        .biaPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Coverage \(coverage) times. \(variants.formatted()) variants. \(flagCount) flags.")
    }

    private func stat(_ value: String, _ label: String, trailing: Bool = false) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 4) {
            MonoText(label, size: 9, trackingEm: 0.08)
            Text(value).font(.biaNumeral(44))
        }
    }

    // MARK: Page 2

    private var researchPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    MonoText("Research // optional", size: 10)
                    DisplayText("Help research", size: 32)
                }

                Text("You can add your results to anonymous research that helps scientists understand genes and disease. It is your choice, and your report stays the same either way.")
                    .font(.biaBody(17))
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                Text("De-identified. Never sold. Change your mind anytime in Profile.")
                    .font(.biaBody(15, .semibold))
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 20) {
                    list("Shared", [
                        "Gene variants and findings",
                        "Age range and sex at birth",
                    ], mark: "checkmark")
                    list("Never shared", [
                        "Your name, email or address",
                        "Your Apple ID or payment details",
                    ], mark: "xmark")
                }
                .padding(16)
                .biaPanel()

                VStack(spacing: 16) {
                    Button("Share anonymously") { decide(true) }
                        .buttonStyle(.biaGreen)
                    Button("Not now") { decide(false) }
                        .buttonStyle(.biaOutline)
                }
                .padding(.trailing, 4)
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
    }

    private func list(_ title: String, _ items: [String], mark: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            MonoText(title, size: 10, weight: .bold, color: .biaInk)
            ForEach(items, id: \.self) { item in
                HStack(spacing: 12) {
                    Image(systemName: mark)
                        .font(.system(size: 12, weight: .black))
                        .frame(width: 16)
                        .accessibilityHidden(true)
                    Text(item).font(.biaBody(15))
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func decide(_ optedIn: Bool) {
        store.setResearchConsent(optedIn: optedIn)
        onComplete()
    }
}
