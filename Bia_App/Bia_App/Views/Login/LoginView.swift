import AuthenticationServices
import SwiftUI

/// 07 Login — full-bleed 390×844 artboard reproduced absolutely; helix area stretches, bottom group anchors.
struct LoginView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var coordinator = AppleSignInCoordinator()
    @State private var isSigningIn = false
    @State private var errorMessage: String?

    private let legend: [(Color, String)] = [
        (.biaAdenine, "Sample"), (.biaCytosine, "Sequence"), (.biaGuanine, "Analysis"), (.biaThymine, "Care"),
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.biaPaper

            helixArea
            topLabels
            tagRow
            content

            bottomGroup
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Color.biaInk)
        .ignoresSafeArea()
        .statusBarHidden()
        .alert("Sign in failed", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: Helix

    private var helixArea: some View {
        ZStack(alignment: .topLeading) {
            HelixSceneView(animated: !reduceMotion)
            Canvas { ctx, size in
                var p = Path()
                func bracket(_ x: CGFloat, _ y: CGFloat, left: Bool, top: Bool) {
                    let bx = left ? x : x + 12, by = top ? y : y + 12
                    p.addRect(CGRect(x: x, y: by, width: 14, height: 2))
                    p.addRect(CGRect(x: bx, y: y, width: 2, height: 14))
                }
                bracket(12, 56, left: true, top: true)
                bracket(size.width - 26, 56, left: false, top: true)
                bracket(12, size.height - 26, left: true, top: false)
                bracket(size.width - 26, size.height - 26, left: false, top: false)
                ctx.fill(p, with: .color(.biaInk))
            }
        }
        .frame(height: 470)
        .clipped()
        .overlay(alignment: .bottom) { Rectangle().fill(Color.biaInk).frame(height: 1.5) }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private var topLabels: some View {
        HStack {
            MonoText("BIA-SYS // Rev 2.0", size: 8)
            Spacer(minLength: 8)
            MonoText("Genomic care interface", size: 8)
        }
        .padding(.horizontal, 20)
        .padding(.top, 28)
        .accessibilityHidden(true)
    }

    private var tagRow: some View {
        HStack {
            MonoText("HLX-01 // Live render", size: 8, weight: .bold, color: .biaInk)
                .padding(.horizontal, 4).padding(.vertical, 1)
                .background(Color.biaPaper)
            Spacer(minLength: 8)
            MonoText("5′ → 3′ ↑", size: 8, weight: .bold, color: .biaInk)
                .padding(.horizontal, 4).padding(.vertical, 1)
                .padding(1)
                .background(Color.biaGreen)
                .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
        }
        .padding(.horizontal, 32)
        .padding(.top, 440)
        .accessibilityHidden(true)
    }

    // MARK: Content

    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("BIA")
                .font(.biaDisplay(110))
                .tracking(-3.3)
                .lineLimit(1)
                .fixedSize()
                .frame(height: 93.5, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Text("It's personal now.")
                .font(.custom("Inter-SemiBold", fixedSize: 20))
                .frame(maxWidth: .infinity, minHeight: 25, alignment: .leading)
            HStack(alignment: .top, spacing: 3) {
                ForEach(legend, id: \.1) { color, name in
                    VStack(alignment: .leading, spacing: 5) {
                        Rectangle().fill(color)
                            .frame(height: 10)
                            .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
                        MonoText(name, size: 7, trackingEm: 0.1).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sample, Sequence, Analysis, Care")
        }
        .padding(.horizontal, 20)
        .padding(.top, 478)
    }

    private var bottomGroup: some View {
        VStack(spacing: 10) {
            MonoText("Sign in to get started", size: 9)
            Button { begin(activating: false) } label: {
                Text("Sign in with Apple")
                    .font(.custom("Inter-SemiBold", fixedSize: 17))
                    .foregroundStyle(Color.biaPaper)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color.biaInk)
                    .contentShape(Rectangle())
            }
            .buttonStyle(LoginPressStyle())
            .accessibilityLabel("Sign in with Apple")

            Button { begin(activating: true) } label: {
                MonoText("Activate an existing kit", size: 10, weight: .bold, color: .biaInk)
                    .frame(height: 44)
                    .overlay(alignment: .bottom) { Rectangle().fill(Color.biaGreen).frame(height: 2) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(LoginPressStyle())
            .accessibilityLabel("Activate an existing kit")
            .accessibilityHint("Signs in with Apple, then opens kit activation")

            #if DEBUG
            Button { store.signInWithTestAccount() } label: {
                MonoText("DEV · Use test account", size: 10, weight: .bold, color: .biaInk)
                    .frame(height: 44)
                    .overlay(alignment: .bottom) { Rectangle().fill(Color.biaInk).frame(height: 1) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(LoginPressStyle())
            .accessibilityLabel("Use test account")
            .accessibilityHint("Development builds only")
            #endif
        }
        .disabled(isSigningIn)
    }

    // MARK: Sign in

    private func begin(activating: Bool) {
        guard !isSigningIn else { return }
        isSigningIn = true
        if activating { store.pendingKitActivation = true }
        Task {
            defer { isSigningIn = false }
            do {
                store.signIn(try await coordinator.signIn())
            } catch {
                store.pendingKitActivation = false
                if let authError = error as? ASAuthorizationError, authError.code == .canceled { return }
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct LoginPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}
