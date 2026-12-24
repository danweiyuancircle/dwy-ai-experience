#if os(iOS)
import SwiftUI
import ESharedKit

/// 宿主提供品牌标题和法律链接；主题颜色沿用 SwiftUI 的 tint。
public struct EAuthUIConfiguration: Sendable {
    public let appName: String
    public let termsURL: URL?
    public let privacyPolicyURL: URL?

    public init(appName: String, termsURL: URL? = nil, privacyPolicyURL: URL? = nil) {
        self.appName = appName
        self.termsURL = termsURL
        self.privacyPolicyURL = privacyPolicyURL
    }
}

/// 完整的邮箱登录、验证码注册和密码重置流程。宿主在完成回调中关闭页面。
/// 注册/登录只通过传入会话管理器安装凭据；退出视图会失效未完成的认证操作。
@MainActor
public struct EAuthFlowView: View {
    @Environment(\.eControlTheme) private var theme
    @State private var model: EAuthFlowModel
    @State private var showsPassword = false
    @Environment(\.locale) private var locale
    @FocusState private var focusedField: Field?
    private let configuration: EAuthUIConfiguration
    private let onAuthenticated: (AuthUser) -> Void
    private let onCancel: (() -> Void)?
    private let googleSignIn: (@MainActor () async throws -> AuthUser)?
    private let appleSignIn: (@MainActor () async throws -> AuthUser)?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private enum Field: Hashable { case email, password, code }

    public init(
        session: EAuthSessionStore,
        configuration: EAuthUIConfiguration,
        onAuthenticated: @escaping (AuthUser) -> Void,
        onCancel: (() -> Void)? = nil
    ) {
        self.init(actions: AuthFlowActions(session: session), configuration: configuration, onAuthenticated: onAuthenticated, onCancel: onCancel)
    }

    /// 各应用复用同一表单，业务准入和生命周期动作由宿主提供。
    public init(
        actions: AuthFlowActions,
        configuration: EAuthUIConfiguration,
        googleSignIn: (@MainActor () async throws -> AuthUser)? = nil,
        appleSignIn: (@MainActor () async throws -> AuthUser)? = nil,
        onAuthenticated: @escaping (AuthUser) -> Void,
        onCancel: (() -> Void)? = nil
    ) {
        _model = State(initialValue: EAuthFlowModel(actions: actions))
        self.configuration = configuration
        self.googleSignIn = googleSignIn
        self.appleSignIn = appleSignIn
        self.onAuthenticated = onAuthenticated
        self.onCancel = onCancel
    }

    public var body: some View {
        Group {
            NavigationStack {
                form
                    .navigationTitle(configuration.appName)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        if let onCancel {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(copy("cancel")) { model.cancel(); onCancel() }
                            }
                        }
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button(copy("done")) { focusedField = nil }
                        }
                    }
            }
        }
        .onDisappear { model.cancel() }
    }

    @ViewBuilder
    private var form: some View {
        @Bindable var model = model
        let pair = theme.accentPair(scheme: colorScheme, contrast: contrast)
            Form {
                Section {
                    Text(copy(subtitleKey))
                        .foregroundStyle(theme.colors.secondary)
                        .listRowBackground(Color.clear)
                }
                Section {
                    TextField(copy("email"), text: $model.email)
                        .foregroundStyle(theme.colors.primary)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .textContentType(.username)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .password }
                        .accessibilityIdentifier("auth.email")
                        .onChange(of: model.email) { _, value in
                            if value.utf8.count > 320 { model.email = String(value.prefix(320)) }
                        }
                    passwordField
                    if model.mode != .login {
                        TextField(copy("code"), text: $model.code)
                            .foregroundStyle(theme.colors.primary)
                            .keyboardType(.numberPad)
                            .textContentType(.oneTimeCode)
                            .focused($focusedField, equals: .code)
                            .accessibilityIdentifier("auth.code")
                            .onChange(of: model.code) { _, value in
                                let filtered = String(value.filter { $0.isASCII && $0.isNumber }.prefix(model.challenge?.codeLength ?? 6))
                                if filtered != value { model.code = filtered }
                            }
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            let seconds = model.resendSeconds(at: context.date)
                            Button(seconds > 0 ? String(format: copy("resendIn"), seconds) : copy("sendCode")) {
                                focusedField = nil
                                Task { await model.sendCode() }
                            }
                            .disabled(model.isBusy || seconds > 0)
                            .accessibilityIdentifier("auth.sendCode")
                        }
                    }
                } footer: {
                    if model.mode != .login { Text(copy("passwordHint")).foregroundStyle(theme.colors.secondary) }
                }
                .disabled(model.isBusy)
                if let message = model.message {
                    Section {
                        Text(copy(message.rawValue))
                            .foregroundStyle(model.isNotice ? theme.colors.secondary : theme.colors.danger)
                            .accessibilityIdentifier("auth.message")
                    }
                }
                Section {
                    Button {
                        focusedField = nil
                        Task {
                            if let user = await model.submit() { onAuthenticated(user) }
                        }
                    } label: {
                        HStack {
                            if model.isBusy { ProgressView().accessibilityLabel(copy("working")) }
                            Text(copy(actionKey))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(pair.accent)
                    .foregroundStyle(pair.foreground)
                    .controlSize(.large)
                    .disabled(model.isBusy)
                    .accessibilityIdentifier("auth.submit")
                    if model.mode == .login {
                        Button(copy("register")) { switchMode(.register) }
                            .accessibilityIdentifier("auth.goRegister")
                        Button(copy("forgotPassword")) { switchMode(.resetPassword) }
                            .accessibilityIdentifier("auth.goReset")
                    } else {
                        Button(copy("backToLogin")) { switchMode(.login) }
                            .accessibilityIdentifier("auth.goLogin")
                    }
                }
                .disabled(model.isBusy)
                if model.mode == .login, googleSignIn != nil || appleSignIn != nil {
                    Section {
                        if let googleSignIn {
                            // 用系统按钮而非 SDK 自带按钮，只用邮箱登录的应用不会链接 Google SDK。
                            Button {
                                focusedField = nil
                                Task { if let user = await model.signIn(using: googleSignIn) { onAuthenticated(user) } }
                            } label: {
                                Text(copy("googleSignIn")).frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .accessibilityIdentifier("auth.google")
                        }
                        if let appleSignIn {
                            Button {
                                focusedField = nil
                                Task { if let user = await model.signIn(using: appleSignIn) { onAuthenticated(user) } }
                            } label: {
                                Label(copy("appleSignIn"), systemImage: "apple.logo")
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(colorScheme == .dark ? .white : .black)
                            .foregroundStyle(colorScheme == .dark ? .black : .white)
                            .accessibilityIdentifier("auth.apple")
                        }
                    }
                    .disabled(model.isBusy)
                }
                if configuration.termsURL != nil || configuration.privacyPolicyURL != nil {
                    Section {
                        Text(copy("legalNotice")).font(.footnote).foregroundStyle(theme.colors.secondary)
                        if let url = configuration.termsURL { Link(copy("terms"), destination: url) }
                        if let url = configuration.privacyPolicyURL { Link(copy("privacy"), destination: url) }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollContentBackground(.hidden)
            .background(theme.colors.background.onTapGesture { focusedField = nil })
    }

    private var passwordField: some View {
        @Bindable var model = model
        return HStack {
            Group {
                if showsPassword { TextField(copy(model.mode == .resetPassword ? "newPassword" : "password"), text: $model.password) }
                else { SecureField(copy(model.mode == .resetPassword ? "newPassword" : "password"), text: $model.password) }
            }
            .foregroundStyle(theme.colors.primary)
            .textContentType(model.mode == .login ? .password : .newPassword)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($focusedField, equals: .password)
            .submitLabel(model.mode == .login ? .go : .next)
            .accessibilityIdentifier("auth.password")
            .onSubmit {
                if model.mode == .login {
                    focusedField = nil
                    Task { if let user = await model.submit() { onAuthenticated(user) } }
                } else { focusedField = .code }
            }
            Button {
                showsPassword.toggle()
            } label: {
                Image(lucide: showsPassword ? "eye-off" : "eye")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(copy(showsPassword ? "hidePassword" : "showPassword"))
        }
    }

    private var subtitleKey: String {
        switch model.mode {
        case .login: "loginSubtitle"
        case .register: "registerSubtitle"
        case .resetPassword: "resetSubtitle"
        }
    }

    private var actionKey: String {
        switch model.mode {
        case .login: "login"
        case .register: "registerAction"
        case .resetPassword: "resetAction"
        }
    }

    private func switchMode(_ mode: AuthFlowMode) {
        focusedField = nil
        showsPassword = false
        model.switchMode(mode)
    }

    private func copy(_ key: String) -> String { AuthStrings.text(key, locale: locale) }
}
#endif
