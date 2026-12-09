import SwiftUI

/// Sheet: four collection steps (each must be checked), optional tracking number, then mark shipped.
struct ShipSampleView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private static let steps = [
        "No food, drink or gum for 30 minutes before.",
        "Fill the tube with saliva up to the line.",
        "Close the lid to release the stabiliser, then shake for 5 seconds.",
        "Seal the tube in the biohazard bag and place it in the return box.",
    ]

    @State private var checked: Set<Int> = []
    @State private var tracking = ""

    private var allChecked: Bool { checked.count == Self.steps.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 10) {
                        MonoText("KIT-03 // COLLECTION", size: 11, weight: .semibold)
                        DisplayText("Ship sample", size: 36)
                    }

                    VStack(spacing: 0) {
                        ForEach(Self.steps.indices, id: \.self) { index in
                            stepRow(index)
                            if index < Self.steps.count - 1 {
                                Rectangle().fill(Color.biaRule).frame(height: 1)
                            }
                        }
                    }

                    BiaField(label: "Tracking number (optional)") {
                        TextField("e.g. 9400 1000 0000 0000", text: $tracking)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .safeAreaInset(edge: .bottom) {
                Button("I've shipped my sample") {
                    store.markSampleShipped(trackingNumber: tracking)
                    dismiss()
                }
                .buttonStyle(.biaGreen)
                .disabled(!allChecked)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(Color.biaPaper)
            }
            .scrollDismissesKeyboard(.interactively)
            .biaScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.font(.biaBody(16, .medium))
                }
            }
        }
    }

    private func stepRow(_ index: Int) -> some View {
        let isOn = checked.contains(index)
        return Button {
            if isOn { checked.remove(index) } else { checked.insert(index) }
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Text(String(format: "%02d", index + 1))
                    .font(.biaNumeral(30))
                    .foregroundStyle(isOn ? Color.biaCytosine : Color.biaInk)
                    .frame(width: 36, alignment: .leading)
                Text(Self.steps[index])
                    .font(.biaBody(16, .medium))
                    .foregroundStyle(Color.biaInk)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    Rectangle().fill(isOn ? Color.biaGreen : Color.biaPaper)
                    Rectangle().strokeBorder(Color.biaInk, lineWidth: 1.5)
                    if isOn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundStyle(Color.biaInk)
                    }
                }
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            }
            .padding(.vertical, 14)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Step \(index + 1): \(Self.steps[index])")
        .accessibilityValue(isOn ? "Done" : "Not done")
        .accessibilityAddTraits(.isToggle)
    }
}
