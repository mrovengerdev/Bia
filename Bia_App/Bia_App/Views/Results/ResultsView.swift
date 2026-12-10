import SwiftUI

struct ResultsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        NavigationStack {
            Group {
                if let report = store.report {
                    ReportContent(report: report)
                } else {
                    LockedResults(stage: store.stage)
                }
            }
            .biaScreen()
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

// MARK: - Before the report

private struct LockedResults: View {
    let stage: JourneyStage

    private var nextStep: String {
        switch stage {
        case .orderKit: "Order your testing kit to begin. Your results will appear here."
        case .kitOrdered: "Your kit is on its way. Activate it when it arrives, then collect your sample."
        case .kitActivated: "Collect your sample and ship it back in the prepaid package."
        case .sampleShipped: "Your sample is on its way to the lab. We will start as soon as it arrives."
        case .sampleReceived: "The lab has your sample. Sequencing starts after a quality check."
        case .sequencing: "Your genome is being read. This is the longest step."
        case .analysis: "We are interpreting your variants. Your report is almost ready."
        case .reportReady: "Your report is ready."
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    MonoText("RPT // LOCKED", size: 10)
                    DisplayText("Results", size: 34)
                }

                VStack(alignment: .leading, spacing: 10) {
                    MonoText("Current step", size: 10, weight: .bold)
                    Text(stage.title)
                        .font(.biaBody(24, .semibold))
                    Text(nextStep)
                        .font(.biaBody(16))
                        .foregroundStyle(Color.biaMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                PipelineTicks(current: stage.phase)
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct PipelineTicks: View {
    let current: PipelinePhase

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(PipelinePhase.allCases) { phase in
                    Rectangle()
                        .fill(fill(phase))
                        .frame(height: 14)
                        .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: phase == current ? 1.5 : 0))
                }
            }
            HStack(spacing: 4) {
                ForEach(PipelinePhase.allCases) { phase in
                    MonoText(phase.label, size: 9, weight: phase == current ? .bold : .regular,
                             color: phase == current ? .biaInk : .biaMuted, trackingEm: 0.08)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("Step \(current.rawValue + 1) of \(PipelinePhase.allCases.count): \(current.label)")
    }

    private func fill(_ phase: PipelinePhase) -> Color {
        if phase.rawValue < current.rawValue { Color.biaAdenine }
        else if phase == current { Color.biaGreen }
        else { Color.biaRule }
    }
}

// MARK: - After the report

private struct ReportContent: View {
    let report: GeneticReport

    private var attentionCount: Int { report.findings.filter { $0.significance.isActionable }.count }
    private var dateString: String {
        report.releasedAt.formatted(.iso8601.year().month().day().dateSeparator(.dash))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    MonoText("Report // \(dateString)", size: 10)
                    DisplayText("Your results", size: 30)
                }

                summaryStrip

                ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                    VStack(alignment: .leading, spacing: 0) {
                        BiaSectionHeader(number: String(format: "%02d", index + 1), title: group.category.label)
                            .padding(.bottom, 4)
                        ForEach(group.findings) { finding in
                            NavigationLink {
                                FindingDetailView(finding: finding)
                            } label: {
                                FindingRow(finding: finding)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                MonoText("Not a diagnosis. Review with your clinician.", size: 9, trackingEm: 0.08)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var groups: [(category: FindingCategory, findings: [Finding])] {
        FindingCategory.allCases.compactMap { category in
            let items = report.findings.filter { $0.category == category }
            return items.isEmpty ? nil : (category, items)
        }
    }

    private var summaryStrip: some View {
        HStack(alignment: .top) {
            stat("\(Int(report.coverage.rounded()))×", "Coverage")
            Spacer(minLength: 8)
            stat(Self.compact(report.variantsCalled), "Variants")
            Spacer(minLength: 8)
            stat("\(attentionCount)", "Needs attention", trailing: true)
        }
        .padding(16)
        .biaPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Coverage \(Int(report.coverage.rounded())) times. \(report.variantsCalled.formatted()) variants called. \(attentionCount) findings need attention.")
    }

    private func stat(_ value: String, _ label: String, trailing: Bool = false) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 4) {
            MonoText(label, size: 9, trackingEm: 0.08)
            Text(value).font(.biaNumeral(40)).foregroundStyle(Color.biaInk)
        }
    }

    static func compact(_ n: Int) -> String {
        n >= 1_000_000 ? String(format: "%.1fM", Double(n) / 1_000_000) : n.formatted()
    }
}

private struct FindingRow: View {
    let finding: Finding

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(finding.title)
                    .font(.biaBody(16, .semibold))
                    .multilineTextAlignment(.leading)
                MonoText("\(finding.gene) · \(finding.variant)", size: 10, trackingEm: 0.06)
                    .lineLimit(1)
                SignificanceTag(significance: finding.significance)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.biaInk)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 14)
        .frame(minHeight: 44)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.biaRule).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(finding.title). \(finding.gene). \(finding.significance.label).")
    }
}

/// Square significance tag: actionable = ink fill with green text, otherwise outline.
struct SignificanceTag: View {
    let significance: Significance

    var body: some View {
        let actionable = significance.isActionable
        Text(significance.label.uppercased())
            .font(.biaMono(9, .bold))
            .tracking(1.2)
            .foregroundStyle(actionable ? Color.biaGreen : Color.biaInk)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(actionable ? Color.biaInk : Color.clear)
            .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
    }
}

#if DEBUG
#Preview("Locked · Kit ordered") { ResultsView().environment(AppStore.preview(.kitOrdered)) }
#Preview("Locked · Sample shipped") { ResultsView().environment(AppStore.preview(.sampleShipped)) }
#Preview("Locked · Sequencing") { ResultsView().environment(AppStore.preview(.sequencing)) }
#Preview("Locked · Analysis") { ResultsView().environment(AppStore.preview(.analysis)) }
#Preview("Report ready") { ResultsView().environment(AppStore.preview(.reportReady)) }
#endif
