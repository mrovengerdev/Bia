import SwiftUI

struct FindingDetailView: View {
    let finding: Finding

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    MonoText("\(finding.gene) // \(finding.variant) · \(finding.zygosity)", size: 10, trackingEm: 0.08)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(finding.title)
                        .font(.biaDisplay(24))
                        .textCase(.uppercase)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    SignificanceTag(significance: finding.significance)
                }

                Text(finding.summary)
                    .font(.biaBody(17))
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                if let likelihood = finding.likelihood {
                    LikelihoodBlock(likelihood: likelihood)
                }

                if !finding.preventiveMeasures.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        BiaSectionHeader(number: "01", title: "Preventive measures")
                        ForEach(Array(finding.preventiveMeasures.enumerated()), id: \.offset) { index, text in
                            HStack(alignment: .firstTextBaseline, spacing: 14) {
                                Text(String(format: "%02d", index + 1))
                                    .font(.biaNumeral(24))
                                    .frame(width: 32, alignment: .leading)
                                    .accessibilityHidden(true)
                                Text(text)
                                    .font(.biaBody(16))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                if !finding.potentialTreatments.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        BiaSectionHeader(number: "02", title: "Potential treatments")
                        ForEach(Array(finding.potentialTreatments.enumerated()), id: \.offset) { _, text in
                            HStack(alignment: .firstTextBaseline, spacing: 14) {
                                Rectangle().fill(Color.biaInk).frame(width: 8, height: 8)
                                    .accessibilityHidden(true)
                                Text(text)
                                    .font(.biaBody(16))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                MonoText("Not a diagnosis. Options listed are for discussion with your clinician.", size: 9, trackingEm: 0.08)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .biaScreen()
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LikelihoodBlock: View {
    let likelihood: Likelihood

    private func percent(_ v: Double) -> String {
        let p = v * 100
        return p < 1 ? String(format: "%.1f%%", p) : String(format: "%.0f%%", p)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            MonoText("Likelihood", size: 10, weight: .bold, color: .biaInk)

            VStack(alignment: .leading, spacing: 14) {
                bar(label: "You", value: likelihood.yourRisk, color: .biaCytosine)
                bar(label: "Average", value: likelihood.populationRisk, color: .biaThymine)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Likelihood")
            .accessibilityValue("You: \(percent(likelihood.yourRisk)). Average person: \(percent(likelihood.populationRisk)).")

            Text(likelihood.explanation)
                .font(.biaBody(15))
                .foregroundStyle(Color.biaMuted)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .biaPanel()
    }

    private func bar(label: String, value: Double, color: Color) -> some View {
        let scale = max(likelihood.yourRisk, likelihood.populationRisk, 0.0001)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .lastTextBaseline) {
                MonoText(label, size: 10, weight: .bold, color: .biaInk)
                Spacer()
                Text(percent(value)).font(.biaNumeral(30))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color.biaRule)
                    Rectangle().fill(color).frame(width: max(4, geo.size.width * value / scale))
                }
                .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
            }
            .frame(height: 16)
        }
    }
}
