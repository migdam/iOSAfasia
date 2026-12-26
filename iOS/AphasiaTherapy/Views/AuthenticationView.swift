//
//  AuthenticationView.swift
//  AphasiaTherapy
//
//  The first screen. Practicing without an account comes first, because an email and a
//  password are a real obstacle with writing or memory difficulties.
//

import SwiftUI

struct AuthenticationView: View {
    @EnvironmentObject private var authManager: AuthenticationManager
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    @State private var isFormShown = false
    @State private var isLoginMode = true
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var name = ""

    private static let minimumPasswordLength = 6

    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 80))
                    .foregroundColor(theme.accent)
                    .accessibilityHidden(true)
                Text(phrases.text("app_name"))
                    .textStyle(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(theme.text)

                languageMenu

                VStack(spacing: 12) {
                    Button(phrases.text("practice_no_account")) { authManager.continueAsGuest() }
                        .buttonStyle(.primary)
                        .accessibilityIdentifier("practice-without-account")
                    Text(phrases.text("practice_no_account_desc"))
                        .textStyle(.body)
                        .foregroundColor(theme.secondaryText)
                }

                if isFormShown {
                    form
                } else {
                    Button(phrases.text("login_or_register")) { isFormShown = true }
                        .buttonStyle(.secondary)
                        .accessibilityIdentifier("show-login")
                }
            }
            .padding(24)
            .padding(.top, 32)
            .readableWidth(480)
        }
        .background(theme.background.ignoresSafeArea())
    }

    /// Reachable before logging in: otherwise someone facing the wrong language could
    /// not get any further.
    private var languageMenu: some View {
        Picker(phrases.text("language_preference"), selection: $localizationManager.currentLanguage) {
            ForEach(Language.allCases) { language in
                Text("\(language.flag) \(language.displayName)").tag(language)
            }
        }
        .pickerStyle(.menu)
        .frame(minHeight: 44)
        .accessibilityIdentifier("language")
    }

    private var form: some View {
        VStack(spacing: 16) {
            Picker(phrases.text("login_or_register"), selection: $isLoginMode) {
                Text(phrases.text("login")).tag(true)
                Text(phrases.text("register")).tag(false)
            }
            .pickerStyle(.segmented)

            if !isLoginMode {
                TextField(phrases.text("name"), text: $name)
                    .textContentType(.name)
                    .modifier(FormField())
            }
            TextField(phrases.text("email"), text: $email)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.emailAddress)
                .modifier(FormField())
            SecureField(phrases.text("password"), text: $password)
                .textContentType(isLoginMode ? .password : .newPassword)
                .modifier(FormField())
            if !isLoginMode {
                SecureField(phrases.text("confirm_password"), text: $confirmPassword)
                    .textContentType(.newPassword)
                    .modifier(FormField())
                Text(phrases.text("password_rule"))
                    .textStyle(.body)
                    .foregroundColor(theme.secondaryText)
            }

            if let errorKey = authManager.errorKey {
                Text(phrases.text(errorKey))
                    .textStyle(.body)
                    .foregroundColor(theme.error)
                    .multilineTextAlignment(.center)
            }

            Button(action: submit) {
                if authManager.isLoading {
                    ProgressView()
                } else {
                    Text(phrases.text(isLoginMode ? "login" : "create_account"))
                }
            }
            .buttonStyle(.primary)
            .disabled(authManager.isLoading || !isFormValid)
        }
        .card()
    }

    private var isFormValid: Bool {
        if isLoginMode {
            return !email.isEmpty && !password.isEmpty
        } else {
            return !email.isEmpty && !name.isEmpty && password == confirmPassword
                && password.count >= Self.minimumPasswordLength
        }
    }

    private func submit() {
        Task {
            if isLoginMode {
                await authManager.login(email: email, password: password)
            } else {
                await authManager.register(
                    email: email,
                    password: password,
                    name: name,
                    language: localizationManager.currentLanguage.rawValue
                )
            }
        }
    }
}

private struct FormField: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .textStyle(.title3)
            .foregroundColor(theme.text)
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1.5))
    }
}

struct AuthenticationView_Previews: PreviewProvider {
    static var previews: some View {
        AuthenticationView()
            .environmentObject(AuthenticationManager())
            .environmentObject(LocalizationManager())
    }
}
