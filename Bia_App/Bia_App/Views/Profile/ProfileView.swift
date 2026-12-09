import SwiftUI

struct ProfileView: View {
    @Environment(AppStore.self) private var store
    @State private var editing = false
    @State private var showingPrivacy = false
    @State private var confirmingDelete = false

    private var researchBinding: Binding<Bool> {
        Binding(get: { store.researchConsent.optedIn },
                set: { store.setResearchConsent(optedIn: $0) })
    }

    private var shortID: String {
        let raw = store.session?.userID.filter { $0.isLetter || $0.isNumber } ?? ""
        return "BIA-" + String(raw.suffix(4)).uppercased()
    }

    private var displayName: String {
        let name = store.profile?.fullName ?? ""
        return name.isEmpty ? "Your profile" : name
    }

    private var email: String {
        let e = store.profile?.email ?? ""
        return e.isEmpty ? (store.session?.email ?? "") : e
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = info?["CFBundleVersion"] as? String ?? "1"
        return "Bia \(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    subjectCard
                    timelineSection
                    patientSection
                    privacySection
                    accountActions
                    MonoText(version, size: 9)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
            .biaScreen()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $editing) {
                if let profile = store.profile { EditProfileSheet(profile: profile) }
            }
            .sheet(isPresented: $showingPrivacy) { PrivacyNoticeSheet() }
            .confirmationDialog("Delete all your data?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) { store.deleteAllData() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently removes your profile, order, results and shares from this device. It can't be undone.")
            }
        }
    }

    // MARK: Subject card

    private var subjectCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                MonoText("Subject file", size: 9)
                Spacer()
                MonoText(shortID, size: 9)
            }
            HStack(spacing: 16) {
                Text(store.profile?.initials ?? "")
                    .font(.biaDisplay(24))
                    .foregroundStyle(Color.biaInk)
                    .frame(width: 72, height: 72)
                    .background(Color.biaGreen)
                    .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1.5))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(displayName)
                        .font(.biaDisplay(18))
                        .textCase(.uppercase)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    if !email.isEmpty {
                        Text(email)
                            .font(.biaBody(14))
                            .foregroundStyle(Color.biaMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .biaPanel()
        .overlay(CornerBrackets(inset: -4))
        .accessibilityElement(children: .combine)
    }

    // MARK: Timeline

    private struct TimelineRow: Identifiable {
        let id: String
        let title: String
        let date: Date?
        let done: Bool
    }

    private var timelineRows: [TimelineRow] {
        var rows: [TimelineRow] = [
            TimelineRow(id: "account", title: "Account created", date: nil, done: true),
            TimelineRow(id: "order", title: "Kit ordered", date: store.order?.placedAt, done: store.order != nil),
            TimelineRow(id: "activated", title: "Kit activated", date: store.kit?.activatedAt, done: store.kit != nil),
            TimelineRow(id: "shipped", title: "Sample shipped", date: store.kit?.sampleShippedAt, done: store.kit?.sampleShippedAt != nil),
        ]
        rows += store.labEvents.map { TimelineRow(id: $0.id.uuidString, title: $0.stage.title, date: $0.date, done: true) }
        return rows
    }

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            BiaSectionHeader(number: "01", title: "Timeline")
                .padding(.bottom, 8)
            ForEach(timelineRows) { row in
                HStack(spacing: 12) {
                    Text(row.title)
                        .font(.biaBody(17, row.done ? .medium : .regular))
                        .foregroundStyle(row.done ? Color.biaInk : Color.biaMuted)
                    Spacer(minLength: 8)
                    MonoText(row.date.map { BiaDateText.dotted($0) } ?? (row.done ? "Done" : "Pending"),
                             size: 11, weight: row.done ? .bold : .regular,
                             color: row.done ? .biaInk : .biaMuted, trackingEm: 0.04)
                }
                .frame(minHeight: 48)
                .accessibilityElement(children: .combine)
                Rectangle().fill(Color.biaRule).frame(height: 1)
            }
        }
    }

    // MARK: Patient

    private var patientSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                BiaSectionHeader(number: "02", title: "Patient")
                Button("Edit") { editing = true }
                    .font(.biaMono(11, .bold))
                    .tracking(1.5)
                    .textCase(.uppercase)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
                    .accessibilityLabel("Edit patient details")
            }
            .padding(.bottom, 4)
            if let p = store.profile {
                detailRow("Date of birth", BiaDateText.dotted(p.dateOfBirth))
                detailRow("Sex at birth", p.sexAtBirth?.label ?? "—")
                detailRow("Phone", p.phone.isEmpty ? "—" : p.phone)
                detailRow("Ships to", p.address.singleLine.isEmpty ? "—" : p.address.singleLine)
                if !p.primaryCareProvider.isEmpty {
                    detailRow("Provider", p.primaryCareProvider)
                }
            }
        }
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            MonoText(label, size: 9)
            Text(value).font(.biaBody(16)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.biaRule).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    // MARK: Privacy

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            BiaSectionHeader(number: "03", title: "Privacy")
                .padding(.bottom, 4)
            Toggle(isOn: researchBinding) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Research consent").font(.biaBody(17, .semibold))
                    MonoText("De-identified studies", size: 9)
                }
            }
            .toggleStyle(BiaOnOffToggleStyle())
            Rectangle().fill(Color.biaRule).frame(height: 1)
            Button {
                showingPrivacy = true
            } label: {
                HStack {
                    Text("Privacy notice").font(.biaBody(17, .medium))
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold))
                }
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens how Bia handles your data")
            Rectangle().fill(Color.biaRule).frame(height: 1)
        }
    }

    // MARK: Account

    private var accountActions: some View {
        VStack(spacing: 20) {
            Button("Sign out") { store.signOut() }
                .buttonStyle(.biaOutline)
            Button(role: .destructive) {
                confirmingDelete = true
            } label: {
                Text("Delete all my data")
                    .font(.biaMono(11, .bold))
                    .tracking(1.6)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.red)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }
}

// MARK: - Edit sheet

private struct EditProfileSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PatientProfile

    init(profile: PatientProfile) {
        _draft = State(initialValue: profile)
    }

    private var canSave: Bool {
        !draft.firstName.trimmingCharacters(in: .whitespaces).isEmpty
            && !draft.lastName.trimmingCharacters(in: .whitespaces).isEmpty
            && draft.sexAtBirth != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    DisplayText("Edit details", size: 24)
                    BiaField(label: "First name") {
                        TextField("First name", text: $draft.firstName).textContentType(.givenName)
                    }
                    BiaField(label: "Last name") {
                        TextField("Last name", text: $draft.lastName).textContentType(.familyName)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        MonoText("Date of birth", size: 9, weight: .bold)
                        DatePicker("Date of birth", selection: $draft.dateOfBirth, in: ...Date.now, displayedComponents: .date)
                            .labelsHidden()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        MonoText("Sex at birth", size: 9, weight: .bold)
                        Picker("Sex at birth", selection: $draft.sexAtBirth) {
                            ForEach(SexAtBirth.allCases) { Text($0.label).tag(Optional($0)) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    BiaField(label: "Phone") {
                        TextField("Phone", text: $draft.phone)
                            .textContentType(.telephoneNumber)
                            .keyboardType(.phonePad)
                    }
                    BiaField(label: "Street address") {
                        TextField("Street address", text: $draft.address.line1).textContentType(.streetAddressLine1)
                    }
                    BiaField(label: "Apt / suite") {
                        TextField("Apt / suite", text: $draft.address.line2).textContentType(.streetAddressLine2)
                    }
                    BiaField(label: "City") {
                        TextField("City", text: $draft.address.city).textContentType(.addressCity)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        BiaField(label: "State") {
                            TextField("State", text: $draft.address.state)
                                .textContentType(.addressState)
                                .textInputAutocapitalization(.characters)
                        }
                        BiaField(label: "ZIP") {
                            TextField("ZIP", text: $draft.address.postalCode)
                                .textContentType(.postalCode)
                                .keyboardType(.numbersAndPunctuation)
                        }
                    }
                    BiaField(label: "Primary care provider", footnote: "Optional. Pre-filled when you share your report.") {
                        TextField("Practice or doctor", text: $draft.primaryCareProvider)
                    }
                    Button("Save changes") {
                        draft.firstName = draft.firstName.trimmingCharacters(in: .whitespaces)
                        draft.lastName = draft.lastName.trimmingCharacters(in: .whitespaces)
                        store.saveProfile(draft)
                        dismiss()
                    }
                    .buttonStyle(.biaGreen)
                    .disabled(!canSave)
                    .padding(.trailing, 4)
                    .padding(.top, 6)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .biaScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }.font(.biaBody(16, .medium))
                }
            }
        }
    }
}

// MARK: - Privacy notice

private struct PrivacyNoticeSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let points: [(String, String)] = [
        ("Your data stays yours", "Your report and personal details are stored on this device with file protection. Nothing is shared unless you choose to."),
        ("Sharing is controlled", "Each provider share has its own access code and expiry date. You can revoke access at any time from the Share tab."),
        ("Research is optional", "If you opt in, only de-identified genetic results are contributed. Your name, email and address are never included. Turn it off whenever you like."),
        ("Delete anytime", "“Delete all my data” on the Profile tab removes your profile, order, results and shares from this device."),
        ("Not medical advice", "Bia provides educational information. Talk to a clinician or genetic counselor before acting on a result."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    DisplayText("Privacy notice", size: 24)
                    ForEach(points, id: \.0) { point in
                        VStack(alignment: .leading, spacing: 6) {
                            MonoText(point.0, size: 10, weight: .bold, color: .biaInk)
                            Text(point.1).font(.biaBody(16)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .biaScreen()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }.font(.biaBody(16, .medium))
                }
            }
        }
    }
}
