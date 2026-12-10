import SwiftUI

struct HomeView: View {
    @Binding var selectedTab: AppTab
    @Environment(AppStore.self) private var store
    @State private var sheet: HomeSheet?

    private enum HomeSheet: String, Identifiable {
        case order, activate, ship
        var id: String { rawValue }
    }

    private struct NextStep: Identifiable {
        let id: String
        let title: String
        let detail: String
        var action: (() -> Void)?
    }

    private var stage: JourneyStage { store.stage }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    hero
                    progress
                    actionArea
                    nextSteps
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .biaScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .order: OrderKitView()
            case .activate: ActivateKitView()
            case .ship: ShipSampleView()
            }
        }
        .onAppear(perform: presentPendingActivation)
        .onChange(of: store.pendingKitActivation) { _, _ in presentPendingActivation() }
    }

    private func presentPendingActivation() {
        guard store.pendingKitActivation, stage == .orderKit || stage == .kitOrdered, sheet == nil else { return }
        sheet = .activate
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            MonoText("Hello, \(store.profile?.firstName ?? "there")", size: 12, weight: .bold, color: .biaInk)
                .lineLimit(1)
            Spacer(minLength: 12)
            MonoText(Date.now.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits)), size: 10)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Hero

    private var heroNumeral: String {
        stage == .orderKit ? "$\(KitOrder.kitPriceCents / 100)" : String(format: "%02d", stage.phase.rawValue + 1)
    }

    private var heroDetail: String {
        switch stage {
        case .orderKit: "A saliva kit with everything you need to sequence your genome. Shipped to your door."
        case .kitOrdered: "Your kit is being prepared and shipped. When it arrives, activate it with the ID on the tube."
        case .kitActivated: "Collect your saliva sample, seal it in the return box and send it to our lab."
        case .sampleShipped: "Your sample is on its way to the lab. We will log it as soon as it arrives."
        case .sampleReceived: "The lab has your sample and it passed intake checks. Sequencing is next."
        case .sequencing: "Your DNA is being read end to end. This is the longest step."
        case .analysis: "We are interpreting your variants and writing your report in plain language."
        case .reportReady: "Your genetic report is ready. See what it found, and what you can do about it."
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            MonoText("SEQ-01 // Whole genome", size: 10, color: Color.biaPaper.opacity(0.7))
            Text(heroNumeral)
                .font(.biaNumeral(96))
                .foregroundStyle(Color.biaGreen)
                .padding(.top, 14)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            DisplayText(stage.title, size: 22, color: .biaPaper)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            Text(heroDetail)
                .font(.biaBody(14))
                .foregroundStyle(Color.biaPaper.opacity(0.78))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.biaInk)
        .padding(8)
        .overlay { CornerBrackets(arm: 16, lineWidth: 2) }
        .accessibilityElement(children: .combine)
    }

    // MARK: Progress

    private var progress: some View {
        let current = stage.phase.rawValue
        return HStack(alignment: .top, spacing: 6) {
            ForEach(PipelinePhase.allCases) { phase in
                let isCurrent = phase.rawValue == current
                let isDone = phase.rawValue < current
                VStack(alignment: .leading, spacing: 8) {
                    Rectangle()
                        .fill(isDone ? phaseColor(phase) : isCurrent ? Color.biaGreen : Color.biaRule)
                        .frame(height: 10)
                        .overlay {
                            if isCurrent { Rectangle().strokeBorder(Color.biaInk, lineWidth: 1.5) }
                        }
                    MonoText(phase.label, size: 9, weight: isCurrent ? .bold : .regular, color: isCurrent ? .biaInk : .biaMuted, trackingEm: 0.08)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(phase.label), \(isDone ? "done" : isCurrent ? "current" : "upcoming")")
            }
        }
    }

    private func phaseColor(_ phase: PipelinePhase) -> Color {
        switch phase {
        case .sample: .biaAdenine
        case .sequence: .biaCytosine
        case .analysis: .biaGuanine
        case .care: .biaThymine
        }
    }

    // MARK: Primary action

    @ViewBuilder private var actionArea: some View {
        switch stage {
        case .orderKit:
            primary("Order kit · $\(KitOrder.kitPriceCents / 100)") { sheet = .order }
        case .kitOrdered:
            primary("Activate kit") { sheet = .activate }
        case .kitActivated:
            primary("Ship your sample") { sheet = .ship }
        case .sampleShipped, .sampleReceived, .sequencing, .analysis:
            VStack(alignment: .leading, spacing: 10) {
                Button {
                    withAnimation(.snappy) { store.advanceLab() }
                } label: {
                    Text("Demo · Simulate lab update")
                        .font(.biaMono(11, .bold))
                        .textCase(.uppercase)
                        .tracking(1.2)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                Text("Demo only: there is no lab connection yet, so this moves your sample to the next step on this device.")
                    .font(.biaBody(12))
                    .foregroundStyle(Color.biaMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .reportReady:
            primary("View results") { selectedTab = .results }
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.biaGreen)
            .padding(.trailing, 4)
            .padding(.bottom, 4)
    }

    // MARK: Next steps

    private var steps: [NextStep] {
        switch stage {
        case .orderKit:
            [
                NextStep(id: "o1", title: "Order your kit", detail: "One payment with Apple Pay."),
                NextStep(id: "o2", title: "Have a kit already?", detail: "Activate it with the ID on the tube.") { sheet = .activate },
            ]
        case .kitOrdered:
            [
                NextStep(id: "k1", title: "Kit ships in 1–2 days", detail: "To the address you gave at checkout."),
                NextStep(id: "k2", title: "Keep the box", detail: "The return label is inside."),
            ]
        case .kitActivated:
            [
                NextStep(id: "a1", title: "No food or drink for 30 minutes", detail: "Then collect your saliva sample."),
                NextStep(id: "a2", title: "Seal and ship", detail: "Use the prepaid return box."),
            ]
        case .sampleShipped:
            [
                NextStep(
                    id: "s1",
                    title: store.kit?.trackingNumber.map { "Tracking \($0)" } ?? "Sample on its way",
                    detail: "Lab intake usually takes 2–3 days."
                ),
                NextStep(id: "s2", title: "Nothing else to do", detail: "We will update this screen."),
            ]
        case .sampleReceived, .sequencing, .analysis:
            [
                NextStep(id: "l1", title: "Sit tight", detail: "Results usually take a few weeks."),
                NextStep(id: "l2", title: "Prepare questions", detail: "Think about what you want to ask your doctor."),
            ]
        case .reportReady:
            [
                NextStep(id: "r1", title: "Share with your doctor", detail: "Send an access code and your PDF report.") { selectedTab = .share },
                NextStep(id: "r2", title: "Review your findings", detail: "Likelihoods, prevention and treatments.") { selectedTab = .results },
            ]
        }
    }

    private var nextSteps: some View {
        VStack(alignment: .leading, spacing: 4) {
            BiaSectionHeader(number: "01", title: "Next steps")
                .padding(.bottom, 8)
            ForEach(Array(steps.prefix(3).enumerated()), id: \.element.id) { index, step in
                if index > 0 { Rectangle().fill(Color.biaRule).frame(height: 1) }
                stepRow(step)
            }
        }
    }

    @ViewBuilder private func stepRow(_ step: NextStep) -> some View {
        let content = HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(step.title)
                    .font(.biaBody(16, .semibold))
                    .foregroundStyle(Color.biaInk)
                Text(step.detail)
                    .font(.biaBody(13))
                    .foregroundStyle(Color.biaMuted)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            if step.action != nil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.biaInk)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())

        if let action = step.action {
            Button(action: action) { content }.buttonStyle(.plain)
        } else {
            content.accessibilityElement(children: .combine)
        }
    }
}

#if DEBUG
#Preview("Order kit") { HomeView(selectedTab: .constant(.home)).environment(AppStore.preview(.orderKit)) }
#Preview("Kit ordered") { HomeView(selectedTab: .constant(.home)).environment(AppStore.preview(.kitOrdered)) }
#Preview("Kit activated") { HomeView(selectedTab: .constant(.home)).environment(AppStore.preview(.kitActivated)) }
#Preview("Sample shipped") { HomeView(selectedTab: .constant(.home)).environment(AppStore.preview(.sampleShipped)) }
#Preview("Sample received") { HomeView(selectedTab: .constant(.home)).environment(AppStore.preview(.sampleReceived)) }
#Preview("Sequencing") { HomeView(selectedTab: .constant(.home)).environment(AppStore.preview(.sequencing)) }
#Preview("Analysis") { HomeView(selectedTab: .constant(.home)).environment(AppStore.preview(.analysis)) }
#Preview("Report ready") { HomeView(selectedTab: .constant(.home)).environment(AppStore.preview(.reportReady)) }
#endif
