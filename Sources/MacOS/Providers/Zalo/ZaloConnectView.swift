import AppKit
import SwiftUI

struct ZaloConnectView: View {
    @Bindable var store: ZaloStore
    var onConnected: (() -> Void)? = nil
    @Environment(\.connectLanguage) private var connectLanguage
    @Environment(\.connectFormUsesSharedBackground) private var sharedBackground
    @Environment(\.colorScheme) private var colorScheme
    @State private var loginTask: Task<Void, Never>?
    @State private var error: String?
    @State private var passwordMode = false
    @State private var phone = ""
    @State private var password = ""
    @State private var country = "VN"
    static let tint = Color(red: 1.0 / 255, green: 128.0 / 255, blue: 198.0 / 255)
    private func tr(_ vi: String, _ en: String) -> String {
        L10n(language: connectLanguage).text(vi, en)
    }
    var body: some View {
        ZStack {
            if !sharedBackground { LiquidGlassBackground(accent: Self.tint).ignoresSafeArea(.container, edges: .top) }
            if store.account != nil && store.needsPostLoginImportPrompt {
                postLoginImportContent
            } else {
                loginFormContent
            }
        }
        .modifier(ZaloBackupKeyPromptModifier(controller: store.backupImport, store: store))
        .onDisappear {
            password = ""
            cancel()
            if store.account != nil {
                store.needsPostLoginImportPrompt = false
            }
        }
    }

    private var loginFormContent: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text(tr("Chào mừng đến Zalo", "Welcome to Zalo"))
                    .font(.googleSans(size: 22, weight: .semibold))
                    .foregroundStyle(ObsidianTokens.onSurface(colorScheme))
                Text(tr(
                    "Đồng bộ tin nhắn cá nhân và nhóm Zalo vào hộp thư hợp nhất.",
                    "Sync your personal and group Zalo chats into your unified inbox."
                ))
                .font(.googleSans(size: 13))
                .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                .multilineTextAlignment(.center)
            }

            // Segmented QR / Phone Mode Tabs (matching Stitch Screen 3)
            if loginTask == nil {
                HStack(spacing: 4) {
                    zaloModeTab(title: tr("Quét mã QR", "Scan QR"), isSelected: !passwordMode) {
                        passwordMode = false
                        password = ""
                        error = nil
                    }
                    zaloModeTab(title: tr("Số điện thoại", "Phone number"), isSelected: passwordMode) {
                        passwordMode = true
                        error = nil
                    }
                }
                .padding(4)
                .background(
                    ObsidianTokens.surfaceContainer(colorScheme),
                    in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: ObsidianTokens.Radius.regular, style: .continuous)
                        .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                }
            }

            if let data = Data(base64Encoded: store.qrImage), let image = NSImage(data: data) {
                // QR Card with Obsidian Viewfinder Brackets
                ZStack {
                    RoundedRectangle(cornerRadius: ObsidianTokens.Radius.lg, style: .continuous)
                        .fill(Color.white)
                    Image(nsImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .padding(14)
                        .accessibilityLabel("Zalo QR code")
                }
                .frame(width: 212, height: 212)
                .overlay {
                    ObsidianViewfinderBrackets(
                        color: ObsidianTokens.primaryAccent(colorScheme),
                        length: 14,
                        thickness: 2,
                        radius: ObsidianTokens.Radius.lg
                    )
                    .padding(-5)
                    .allowsHitTesting(false)
                }
                .padding(.vertical, 4)

                // Monospace status pill
                HStack(spacing: 7) {
                    Circle()
                        .fill(store.qrStatus == "confirm" ? ObsidianTokens.success : ObsidianTokens.warning)
                        .frame(width: 7, height: 7)
                    Text(store.qrStatus == "confirm"
                         ? tr("Xác nhận đăng nhập trên điện thoại", "Confirm login on your phone")
                         : tr("Đang chờ quét mã QR", "Waiting for QR scan"))
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(ObsidianTokens.surfaceContainer(colorScheme), in: Capsule())
                .overlay {
                    Capsule().strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                }
            } else if !passwordMode {
                // Numbered 3-Step Guide Card
                VStack(alignment: .leading, spacing: 10) {
                    zaloStepRow(number: "1", text: tr("Mở ứng dụng Zalo trên điện thoại", "Open the Zalo app on your phone"))
                    zaloStepRow(number: "2", text: tr("Chọn biểu tượng quét mã QR ở góc trên bên phải", "Tap the QR scanner icon in the top-right corner"))
                    zaloStepRow(number: "3", text: tr("Xác nhận đăng nhập trên điện thoại để hoàn tất", "Confirm login on your phone to finish"))
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    ObsidianTokens.surfaceContainer(colorScheme),
                    in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.md, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: ObsidianTokens.Radius.md, style: .continuous)
                        .strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                }
            }

            if passwordMode && loginTask == nil {
                VStack(spacing: 10) {
                    TextField(tr("Số điện thoại", "Phone number"), text: $phone)
                        .textFieldStyle(LiquidGlassTextFieldStyle())
                    SecureField(tr("Mật khẩu", "Password"), text: $password)
                        .textFieldStyle(LiquidGlassTextFieldStyle())
                    TextField(tr("Mã quốc gia ISO", "Country ISO code"), text: $country)
                        .textFieldStyle(LiquidGlassTextFieldStyle())
                }
            }

            Button {
                if loginTask != nil { cancel() }
                else if passwordMode { signInWithPassword() }
                else { signIn() }
            } label: {
                HStack(spacing: 8) {
                    if loginTask != nil && store.qrImage.isEmpty { ProgressView().controlSize(.small) }
                    Text(loginTask != nil ? tr("Hủy", "Cancel") :
                         passwordMode ? tr("Đăng nhập", "Sign in") : tr("Tạo mã QR đăng nhập", "Generate QR code"))
                }
            }
            .buttonStyle(ObsidianPrimaryButtonStyle(height: 38, fillsWidth: true))
            .disabled(passwordMode && loginTask == nil && (phone.isEmpty || password.isEmpty || country.count != 2))

            if let error {
                Text(error)
                    .font(.googleSans(size: 12))
                    .foregroundStyle(ObsidianTokens.error)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(width: 440)
        .padding(24)
    }

    private func zaloModeTab(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.googleSans(size: 12.5, weight: .medium))
                .foregroundStyle(isSelected ? ObsidianTokens.onSurface(colorScheme) : ObsidianTokens.onSurfaceVariant(colorScheme))
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(
                    isSelected ? ObsidianTokens.surfaceHigh(colorScheme) : Color.clear,
                    in: RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous)
                )
                .contentShape(RoundedRectangle(cornerRadius: ObsidianTokens.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func zaloStepRow(number: String, text: String) -> some View {
        HStack(spacing: 10) {
            Text(number)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(ObsidianTokens.primaryAccent(colorScheme))
                .frame(width: 22, height: 22)
                .background(ObsidianTokens.surfaceHigh(colorScheme), in: Circle())
                .overlay {
                    Circle().strokeBorder(ObsidianTokens.outlineVariant(colorScheme), lineWidth: 1)
                }
            Text(text)
                .font(.googleSans(size: 12.5))
                .foregroundStyle(ObsidianTokens.onSurfaceVariant(colorScheme))
        }
    }

    private var postLoginImportContent: some View {
        let controller = store.backupImport
        return VStack(spacing: 16) {
            ProviderMark(provider: .zalo, size: 58)
            VStack(spacing: 4) {
                Text(tr("Đã đăng nhập Zalo", "Zalo connected"))
                    .font(.googleSans(size: 21, weight: .bold))
                Text(tr(
                    "Nhập lịch sử tin nhắn từ Zalo PC theo hướng dẫn bên dưới hoặc bỏ qua để nhập sau.",
                    "Import message history from Zalo PC using the guide below, or skip to import later."
                ))
                .font(.googleSans(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            }

            ZaloExportGuideCard(compact: true)

            if let status = controller.backupStatus {
                HStack(spacing: 8) {
                    if controller.isImporting {
                        ProgressView().controlSize(.small)
                    }
                    Text(status)
                        .font(.googleSans(size: 12))
                        .foregroundStyle(controller.isCompleted ? .green : .secondary)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(spacing: 10) {
                if controller.backupJobID != nil {
                    Button {
                        Task { await controller.cancelBackup(store: store) }
                    } label: {
                        Text(controller.cancelingBackup ? tr("Đang hủy…", "Canceling…") : tr("Hủy nhập", "Cancel import"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ConnectButtonStyle(tint: .orange, isSecondary: true))
                    .disabled(controller.cancelingBackup)
                } else {
                    Button {
                        controller.pickBackupFile(store: store)
                    } label: {
                        Text(controller.startingBackup
                             ? tr("Đang bắt đầu nhập…", "Starting import…")
                             : tr("Chọn tệp sao lưu (.zl.zip)…", "Import backup (.zl.zip)…"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ConnectButtonStyle(tint: Self.tint, isSecondary: false))
                    .disabled(controller.startingBackup || store.api == nil)
                }

                Button {
                    completePostLoginPrompt()
                } label: {
                    Text(
                        controller.isCompleted
                            ? tr("Hoàn tất & vào Zalo", "Done & open Zalo")
                            : controller.isImporting
                                ? tr("Tiếp tục vào Zalo (nhập nền)", "Continue to Zalo (import in background)")
                                : tr("Bỏ qua, nhập sau", "Skip for now")
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(ConnectButtonStyle(tint: Self.tint, isSecondary: true))
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle")
                    .font(.system(size: 12))
                    .foregroundStyle(Self.tint)
                    .padding(.top, 1)
                Text(tr(
                    "Nếu bỏ qua, bạn có thể mở lại giao diện đồng bộ bất cứ lúc nào tại: Cài đặt → Nền tảng → Zalo → Đồng bộ tin nhắn Zalo.",
                    "If you skip, you can reopen sync anytime at: Settings → Platform → Zalo → Zalo Message Sync."
                ))
                .font(.googleSans(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .frame(width: 500)
        .padding(24)
    }

    private func completePostLoginPrompt() {
        store.needsPostLoginImportPrompt = false
        onConnected?()
    }
    private func signIn() {
        error = nil
        loginTask = Task {
            defer { loginTask = nil }
            do {
                try await store.signInQR()
                if store.account != nil {
                    store.needsPostLoginImportPrompt = true
                }
            }
            catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
    private func signInWithPassword() {
        error = nil
        let submittedPassword = password
        password = ""
        let submittedPhone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        let submittedCountry = country.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        loginTask = Task {
            defer { loginTask = nil }
            do {
                try await store.signInPassword(phone: submittedPhone, password: submittedPassword, iso: submittedCountry)
                if store.account != nil {
                    store.needsPostLoginImportPrompt = true
                }
            }
            catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
    private func cancel() { loginTask?.cancel() }
}
