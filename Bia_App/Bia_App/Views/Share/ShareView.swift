import SwiftUI

// MARK: - Shared bits (also used by ProfileView)

/// Square ON/OFF toggle in the lab style. Keeps Toggle semantics for accessibility.
struct BiaOnOffToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 14) {
                configuration.label
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 0) {
                    MonoText(configuration.isOn ? "On" : "Off", size: 10, weight: .bold, color: .biaInk, trackingEm: 0.1)
                        .frame(maxWidth: .infinity)
                    Rectangle().fill(Color.biaInk).frame(width: 22)
                }
                .frame(width: 80, height: 36)
                .background(configuration.isOn ? Color.biaGreen : Color.biaPaper)
                .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1.5))
                .environment(\.layoutDirection, configuration.isOn ? .leftToRight : .rightToLeft)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

enum BiaDateText {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy.MM.dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    static func dotted(_ date: Date) -> String { formatter.string(from: date) }
}

// MARK: - ShareView

struct ShareView: View {
    @Environment(AppStore.self) private var store
    @State private var showingForm = false
    @State private var pdfURL: URL?
    @State private var revoking: ReportShare?

    private var providers: [ReportShare] { store.shares.filter { $0.kind == .provider } }

    private var researchBinding: Binding<Bool> {
        Binding(get: { store.researchConsent.optedIn },
                set: { store.setResearchConsent(optedIn: $0) })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    VStack(alignment: .leading, spacing: 10) {
                        MonoText("SHR-01 // Your report, your call", size: 10)
                        DisplayText("Share", size: 34)
                    }
                    if let report = store.report {
                        providersSection(report)
                        exportSection
                        researchSection
                    } else {
                        lockedPanel
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
            .biaScreen()
            .toolbar(.hidden, for: .navigationBar)
            .task(id: store.report?.id) { renderPDF() }
            .task(id: store.profile) { renderPDF() }
            .sheet(isPresented: $showingForm) {
                ProviderShareSheet(pdfURL: pdfURL)
            }
            .confirmationDialog(
                "Revoke access?",
                isPresented: Binding(get: { revoking != nil }, set: { if !$0 { revoking = nil } }),
                titleVisibility: .visible,
                presenting: revoking
            ) { share in
                Button("Revoke access", role: .destructive) { store.revokeShare(id: share.id) }
                Button("Keep access", role: .cancel) {}
            } message: { share in
                Text("\(share.recipientName) will no longer be able to open your report with this code.")
            }
        }
    }

    private func renderPDF() {
        guard let report = store.report, let profile = store.profile else { pdfURL = nil; return }
        pdfURL = ReportPDF.render(report: report, profile: profile)
    }

    // MARK: Sections

    private var lockedPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            MonoText("Locked until results", size: 10, weight: .bold, color: .biaInk)
            Text("Sharing unlocks when your results arrive. Then you can send your report to a doctor, download a PDF, or choose to contribute anonymously to research.")
                .font(.biaBody(16))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .biaPanel()
        .overlay(CornerBrackets(inset: -4).padding(0))
    }

    private func providersSection(_ report: GeneticReport) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            BiaSectionHeader(number: "01", title: "Providers")
            if providers.isEmpty {
                Text("You haven't shared your report with anyone yet. Each share gets its own access code and can be revoked at any time.")
                    .font(.biaBody(15))
                    .foregroundStyle(Color.biaMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 12) {
                    ForEach(providers) { share in shareRow(share) }
                }
            }
            Button("Share with a provider") { showingForm = true }
                .buttonStyle(.biaGreen)
                .padding(.trailing, 4)
                .padding(.bottom, 4)
                .disabled(pdfURL == nil)
        }
    }

    private func shareRow(_ share: ReportShare) -> some View {
        let revoked = share.revokedAt != nil
        let expired = !revoked && share.expiresAt <= .now
        let status = revoked ? "Revoked" : expired ? "Expired \(BiaDateText.dotted(share.expiresAt))" : "Expires \(BiaDateText.dotted(share.expiresAt))"
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(share.recipientName).font(.biaBody(17, .semibold))
                    if !share.organization.isEmpty {
                        Text(share.organization).font(.biaBody(14)).foregroundStyle(Color.biaMuted)
                    }
                }
                Spacer(minLength: 8)
                MonoText(status, size: 9, weight: .bold, color: share.isActive ? .biaInk : .biaMuted)
                    .multilineTextAlignment(.trailing)
            }
            HStack {
                MonoText("Code", size: 9)
                Text(share.accessCode)
                    .font(.biaMono(15, .bold))
                    .tracking(3)
                    .strikethrough(!share.isActive)
                    .foregroundStyle(share.isActive ? Color.biaInk : Color.biaMuted)
                    .textSelection(.enabled)
                Spacer()
                if share.isActive {
                    Button("Revoke") { revoking = share }
                        .font(.biaMono(10, .bold))
                        .tracking(1.4)
                        .textCase(.uppercase)
                        .foregroundStyle(Color.biaInk)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
                        .accessibilityLabel("Revoke access for \(share.recipientName)")
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .biaPanel(share.isActive ? .biaBench : .biaPaper)
        .accessibilityElement(children: .contain)
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            BiaSectionHeader(number: "02", title: "Export")
            Text("A formatted PDF of your full report, to keep or print.")
                .font(.biaBody(15))
                .foregroundStyle(Color.biaMuted)
            if let pdfURL {
                ShareLink(item: pdfURL, preview: SharePreview("Bia report")) {
                    Text("Download PDF report")
                }
                .buttonStyle(.biaOutline)
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 56)
            }
        }
    }

    private var researchSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            BiaSectionHeader(number: "03", title: "Research")
            Toggle(isOn: researchBinding) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Anonymous research").font(.biaBody(17, .semibold))
                    MonoText(store.researchConsent.optedIn ? "Contributing" : "Not contributing", size: 9)
                }
            }
            .toggleStyle(BiaOnOffToggleStyle())
            Text("Contribute de-identified results to genetics studies. Your name and contact details are never included, and you can turn this off any time.")
                .font(.biaBody(14))
                .foregroundStyle(Color.biaMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Provider share sheet

private struct ProviderShareSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let pdfURL: URL?

    @State private var name = ""
    @State private var email = ""
    @State private var organization = ""
    @State private var days = 30
    @State private var created: ReportShare?
    @FocusState private var focus: Field?

    private enum Field { case name, email, organization }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canCreate: Bool { !trimmedName.isEmpty && trimmedEmail.contains("@") && trimmedEmail.contains(".") }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let created { confirmation(created) } else { form }
            }
            .scrollDismissesKeyboard(.interactively)
            .biaScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(created == nil ? "Cancel" : "Close") { dismiss() }
                        .font(.biaBody(16, .medium))
                }
            }
            .onAppear {
                if organization.isEmpty, let pcp = store.profile?.primaryCareProvider, !pcp.isEmpty {
                    organization = pcp
                }
            }
        }
        .interactiveDismissDisabled(created == nil && !name.isEmpty)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 8) {
                MonoText("SHR-02 // New provider share", size: 10)
                DisplayText("Share with a provider", size: 24)
            }
            BiaField(label: "Provider name") {
                TextField("Dr. Jane Rivera", text: $name)
                    .textContentType(.name)
                    .focused($focus, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { focus = .email }
            }
            BiaField(label: "Email") {
                TextField("jane@clinic.org", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focus = .organization }
            }
            BiaField(label: "Organization / practice") {
                TextField("Riverside Family Medicine", text: $organization)
                    .textContentType(.organizationName)
                    .focused($focus, equals: .organization)
                    .submitLabel(.done)
                    .onSubmit { focus = nil }
            }
            VStack(alignment: .leading, spacing: 8) {
                MonoText("Access lasts", size: 9, weight: .bold)
                HStack(spacing: 8) {
                    ForEach([7, 30, 90], id: \.self) { option in chip(option) }
                }
            }
            Button("Create share") {
                focus = nil
                created = store.addShare(kind: .provider, name: trimmedName, email: trimmedEmail,
                                         organization: organization.trimmingCharacters(in: .whitespacesAndNewlines),
                                         validForDays: days)
            }
            .buttonStyle(.biaGreen)
            .disabled(!canCreate)
            .padding(.trailing, 4)
            .padding(.top, 6)
        }
        .padding(20)
    }

    private func chip(_ option: Int) -> some View {
        let selected = days == option
        return Button {
            days = option
        } label: {
            MonoText("\(option) days", size: 11, weight: .bold, color: .biaInk, trackingEm: 0.06)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? Color.biaGreen : Color.biaPaper)
                .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: selected ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(option) days")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func confirmation(_ share: ReportShare) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 8) {
                MonoText("SHR-02 // Share created", size: 10)
                DisplayText("Send the code", size: 24)
            }
            VStack(alignment: .leading, spacing: 10) {
                MonoText("Access code", size: 9, weight: .bold)
                Text(share.accessCode)
                    .font(.biaMono(40, .bold))
                    .tracking(6)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .textSelection(.enabled)
                MonoText("Valid until \(BiaDateText.dotted(share.expiresAt))", size: 9)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .biaPanel()
            .overlay(CornerBrackets(inset: -4))
            .accessibilityElement(children: .combine)

            Text("\(share.recipientName) needs this code to open the report. It is included in the message below.")
                .font(.biaBody(15))
                .foregroundStyle(Color.biaMuted)
                .fixedSize(horizontal: false, vertical: true)

            if let pdfURL {
                ShareLink(item: pdfURL,
                          subject: Text("Genomic report from \(store.profile?.fullName ?? "a Bia patient")"),
                          message: Text(message(for: share)),
                          preview: SharePreview("Bia report")) {
                    Text("Send report")
                }
                .buttonStyle(.biaGreen)
                .padding(.trailing, 4)
            }
            Button("Done") { dismiss() }
                .buttonStyle(.biaOutline)
        }
        .padding(20)
    }

    private func message(for share: ReportShare) -> String {
        let patient = store.profile?.fullName ?? "a patient"
        return """
        Hello \(share.recipientName),

        I'm sharing my Bia genomic report (PDF attached) so we can review it together. \
        Your access code is \(share.accessCode), valid until \(BiaDateText.dotted(share.expiresAt)). \
        Please keep the report confidential.

        \(patient)
        """
    }
}
