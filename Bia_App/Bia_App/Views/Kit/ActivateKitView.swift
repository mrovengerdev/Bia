import SwiftUI

/// Sheet: enter the `BIA-XXXX-XXXX` ID printed on the collection tube.
struct ActivateKitView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var kitID = ""
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    MonoText("KIT-02 // ACTIVATION", size: 11, weight: .semibold)
                    DisplayText("Activate kit", size: 36)
                    Text("Find the ID on your collection tube.")
                        .font(.biaBody(16)).foregroundStyle(Color.biaMuted)
                }

                VStack(alignment: .leading, spacing: 8) {
                    MonoText("Kit ID", size: 9, weight: .bold)
                    TextField("BIA-XXXX-XXXX", text: $kitID)
                        .font(.biaMono(24, .bold))
                        .foregroundStyle(Color.biaInk)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)
                        .textContentType(.none)
                        .submitLabel(.go)
                        .focused($focused)
                        .onSubmit(activate)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 64)
                        .background(Color.biaBench)
                        .overlay(Rectangle().strokeBorder(errorMessage == nil ? Color.biaInk : Color.red, lineWidth: errorMessage == nil ? 1 : 1.5))
                        .onChange(of: kitID) { _, new in
                            let formatted = Kit.normalize(new)
                            if formatted != new { kitID = formatted }
                            errorMessage = nil
                        }
                        .accessibilityLabel("Kit ID")
                    if let errorMessage {
                        Text(errorMessage)
                            .font(.biaBody(14, .medium))
                            .foregroundStyle(Color.red)
                            .accessibilityAddTraits(.isStaticText)
                    }
                }

                Spacer(minLength: 0)

                Button("Activate", action: activate)
                    .buttonStyle(.biaGreen)
                    .disabled(kitID.isEmpty)
                    .padding(.bottom, 8)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .biaScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.font(.biaBody(16, .medium))
                }
            }
            .task { focused = true }
        }
    }

    private func activate() {
        do {
            try store.activateKit(id: kitID)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
