import SwiftUI

/// README step 1 — "Register patient information". Three short steps shown right after Sign in with Apple.
struct RegistrationView: View {
    @Environment(AppStore.self) private var store

    private enum Field: Hashable {
        case firstName, lastName
        case email, phone
        case line1, line2, city, state, postalCode, country, provider
    }

    @State private var step = 0
    @State private var profile = PatientProfile()
    @State private var consented = false
    @State private var didPrefill = false
    @FocusState private var focus: Field?

    private let stepCount = 3
    private let tickColors: [Color] = [.biaAdenine, .biaCytosine, .biaGuanine]

    // MARK: Body

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    Group {
                        switch step {
                        case 0: aboutStep
                        case 1: contactStep
                        default: shippingStep
                        }
                    }
                    .id(step)
                    .transition(.opacity)
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: focus) { _, field in
                guard let field else { return }
                withAnimation(.snappy) { proxy.scrollTo(field, anchor: .center) }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .biaScreen()
        .onAppear(perform: prefillFromApple)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                ForEach(0..<stepCount, id: \.self) { index in
                    Rectangle()
                        .fill(index <= step ? tickColors[index] : Color.biaRule)
                        .frame(height: 5)
                        .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: index <= step ? 1 : 0))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(step + 1) of \(stepCount)")

            MonoText("Step 0\(step + 1) / 0\(stepCount)", size: 10, weight: .bold)
                .accessibilityHidden(true)

            DisplayText(stepTitle, size: 30)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)

            Text(stepSubtitle)
                .font(.biaBody(15))
                .foregroundStyle(Color.biaMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var stepTitle: String {
        switch step {
        case 0: "About you"
        case 1: "Contact"
        default: "Shipping"
        }
    }

    private var stepSubtitle: String {
        switch step {
        case 0: "Your details match your sample to your results."
        case 1: "How we reach you about your kit and results."
        default: "Where we send your testing kit."
        }
    }

    // MARK: Step 1 — About you

    private var aboutStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            BiaField(label: "First name") {
                TextField("First name", text: $profile.firstName)
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .firstName)
                    .submitLabel(.next)
                    .onSubmit { focus = .lastName }
            }
            .id(Field.firstName)

            BiaField(label: "Last name") {
                TextField("Last name", text: $profile.lastName)
                    .textContentType(.familyName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .lastName)
                    .submitLabel(.done)
                    .onSubmit { focus = nil }
            }
            .id(Field.lastName)

            VStack(alignment: .leading, spacing: 6) {
                BiaField(label: "Date of birth") {
                    DatePicker(
                        "Date of birth",
                        selection: $profile.dateOfBirth,
                        in: ...Date.now,
                        displayedComponents: .date
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if !isAdult {
                    inlineError("You must be at least 18 years old to use Bia.")
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                MonoText("Sex assigned at birth", size: 9, weight: .bold)
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(SexAtBirth.allCases) { option in
                        sexChip(option)
                    }
                }
                MonoText("Used only to interpret your variants", size: 9, trackingEm: 0.08)
            }
        }
    }

    private func sexChip(_ option: SexAtBirth) -> some View {
        let selected = profile.sexAtBirth == option
        return Button {
            profile.sexAtBirth = option
            focus = nil
        } label: {
            Text(option.label)
                .font(.biaBody(15, .semibold))
                .foregroundStyle(selected ? Color.biaGreen : Color.biaInk)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 50)
                .padding(.horizontal, 8)
                .background(selected ? Color.biaInk : Color.biaBench)
                .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: selected ? 1.5 : 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sex assigned at birth: \(option.label)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Step 2 — Contact

    private var contactStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                BiaField(label: "Email") {
                    TextField("name@example.com", text: $profile.email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focus = .phone }
                }
                .id(Field.email)
                if showEmailError {
                    inlineError("Enter a valid email address.")
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                BiaField(label: "Phone") {
                    TextField("(555) 123-4567", text: $profile.phone)
                        .textContentType(.telephoneNumber)
                        .keyboardType(.phonePad)
                        .focused($focus, equals: .phone)
                        .toolbar {
                            ToolbarItemGroup(placement: .keyboard) {
                                Spacer()
                                Button("Done") { focus = nil }
                                    .font(.biaBody(16, .semibold))
                            }
                        }
                }
                .id(Field.phone)
                if showPhoneError {
                    inlineError("Enter a phone number with at least 10 digits.")
                }
            }
        }
    }

    // MARK: Step 3 — Shipping

    private var shippingStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            BiaField(label: "Address line 1") {
                TextField("Street address", text: $profile.address.line1)
                    .textContentType(.streetAddressLine1)
                    .textInputAutocapitalization(.words)
                    .focused($focus, equals: .line1)
                    .submitLabel(.next)
                    .onSubmit { focus = .line2 }
            }
            .id(Field.line1)

            BiaField(label: "Address line 2 (optional)") {
                TextField("Apt, suite, unit", text: $profile.address.line2)
                    .textContentType(.streetAddressLine2)
                    .textInputAutocapitalization(.words)
                    .focused($focus, equals: .line2)
                    .submitLabel(.next)
                    .onSubmit { focus = .city }
            }
            .id(Field.line2)

            BiaField(label: "City") {
                TextField("City", text: $profile.address.city)
                    .textContentType(.addressCity)
                    .textInputAutocapitalization(.words)
                    .focused($focus, equals: .city)
                    .submitLabel(.next)
                    .onSubmit { focus = .state }
            }
            .id(Field.city)

            HStack(alignment: .top, spacing: 12) {
                BiaField(label: "State") {
                    TextField("State", text: $profile.address.state)
                        .textContentType(.addressState)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .state)
                        .submitLabel(.next)
                        .onSubmit { focus = .postalCode }
                }
                .id(Field.state)
                BiaField(label: "ZIP") {
                    TextField("ZIP", text: $profile.address.postalCode)
                        .textContentType(.postalCode)
                        .keyboardType(.numbersAndPunctuation)
                        .focused($focus, equals: .postalCode)
                        .submitLabel(.next)
                        .onSubmit { focus = .country }
                }
                .id(Field.postalCode)
            }

            BiaField(label: "Country") {
                TextField("Country", text: $profile.address.country)
                    .textContentType(.countryName)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .country)
                    .submitLabel(.next)
                    .onSubmit { focus = .provider }
            }
            .id(Field.country)

            BiaField(label: "Primary care provider (optional)", footnote: "We can pre-fill them as someone to share results with.") {
                TextField("Provider name", text: $profile.primaryCareProvider)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                    .focused($focus, equals: .provider)
                    .submitLabel(.done)
                    .onSubmit { focus = nil }
            }
            .id(Field.provider)

            consentRow
        }
    }

    private var consentRow: some View {
        Button {
            consented.toggle()
            focus = nil
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Rectangle()
                    .fill(consented ? Color.biaGreen : Color.biaPaper)
                    .frame(width: 26, height: 26)
                    .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1.5))
                    .overlay {
                        if consented {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .heavy))
                                .foregroundStyle(Color.biaInk)
                        }
                    }
                Text("I consent to Bia processing my genetic data under the Privacy Notice (HIPAA).")
                    .font(.biaBody(15))
                    .foregroundStyle(Color.biaInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("I consent to Bia processing my genetic data under the Privacy Notice (HIPAA). Required.")
        .accessibilityValue(consented ? "Checked" : "Unchecked")
        .accessibilityAddTraits(.isButton)
        .id("consent")
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 4) {
            Button(action: advance) {
                Text(step == stepCount - 1 ? "Finish" : "Continue")
            }
            .buttonStyle(.biaGreen)
            .disabled(!stepIsValid)
            .padding(.trailing, 4)
            .padding(.bottom, 4)

            Button(action: secondaryAction) {
                MonoText(step == 0 ? "Sign out" : "Back", size: 11, weight: .bold, color: .biaMuted)
                    .underline()
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(step == 0 ? "Sign out" : "Back to step \(step)")
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 6)
        .background(Color.biaPaper.shadow(.drop(color: Color.biaInk.opacity(0.08), radius: 0, y: -1)))
    }

    // MARK: Actions

    private func advance() {
        focus = nil
        if step < stepCount - 1 {
            withAnimation(.snappy) { step += 1 }
        } else {
            store.saveProfile(trimmedProfile)
        }
    }

    private func secondaryAction() {
        focus = nil
        if step == 0 {
            store.signOut()
        } else {
            withAnimation(.snappy) { step -= 1 }
        }
    }

    private func prefillFromApple() {
        guard !didPrefill else { return }
        didPrefill = true
        guard let session = store.session else { return }
        if profile.firstName.isEmpty { profile.firstName = session.givenName ?? "" }
        if profile.lastName.isEmpty { profile.lastName = session.familyName ?? "" }
        if profile.email.isEmpty { profile.email = session.email ?? "" }
    }

    private var trimmedProfile: PatientProfile {
        var p = profile
        func t(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        p.firstName = t(p.firstName)
        p.lastName = t(p.lastName)
        p.email = t(p.email)
        p.phone = t(p.phone)
        p.address.line1 = t(p.address.line1)
        p.address.line2 = t(p.address.line2)
        p.address.city = t(p.address.city)
        p.address.state = t(p.address.state)
        p.address.postalCode = t(p.address.postalCode)
        p.address.country = t(p.address.country)
        p.primaryCareProvider = t(p.primaryCareProvider)
        return p
    }

    // MARK: Validation

    private var isAdult: Bool {
        guard let cutoff = Calendar.current.date(byAdding: .year, value: -18, to: .now) else { return true }
        return profile.dateOfBirth <= cutoff
    }

    private var emailIsValid: Bool {
        let email = profile.email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.contains(where: \.isWhitespace),
              let at = email.firstIndex(of: "@"),
              at != email.startIndex else { return false }
        return email[email.index(after: at)...].contains(Character("."))
            && !email.hasSuffix(".")
            && !email.hasSuffix("@")
    }

    private var phoneIsValid: Bool {
        profile.phone.filter(\.isNumber).count >= 10
    }

    private var showEmailError: Bool {
        !profile.email.isEmpty && focus != .email && !emailIsValid
    }

    private var showPhoneError: Bool {
        !profile.phone.isEmpty && focus != .phone && !phoneIsValid
    }

    private var stepIsValid: Bool {
        switch step {
        case 0:
            !profile.firstName.trimmingCharacters(in: .whitespaces).isEmpty
                && !profile.lastName.trimmingCharacters(in: .whitespaces).isEmpty
                && isAdult
                && profile.sexAtBirth != nil
        case 1:
            emailIsValid && phoneIsValid
        default:
            profile.address.isComplete && consented
        }
    }

    private func inlineError(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .accessibilityHidden(true)
            Text(message)
                .font(.biaBody(13, .medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.biaInk)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.biaGuanine)
        .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}
