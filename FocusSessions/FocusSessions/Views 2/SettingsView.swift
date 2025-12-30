import SwiftUI

struct SettingsView: View {
    @ObservedObject var dndManager: DNDManager
    var onClose: () -> Void

    // API key is held locally in the field and committed to the Keychain on save.
    @State private var apiKeyField = ""
    @State private var keySaved = false
    // Mirror of whether the SELECTED provider has a stored key, so set/delete and
    // provider switches re-render the UI (a computed Keychain read gives no change signal).
    @State private var hasKey = false
    @AppStorage("aiProvider") private var aiProvider = AIProvider.claude.rawValue
    @AppStorage("deepseekModel") private var deepseekModel = "deepseek-chat"

    private var currentProvider: AIProvider {
        AIProvider(rawValue: aiProvider) ?? .claude
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header

                section("AI Day Planner") {
                    Picker("Provider", selection: $aiProvider) {
                        ForEach(AIProvider.allCases) { provider in
                            Text(provider.displayName).tag(provider.rawValue)
                        }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: aiProvider) { _ in
                        // Switching providers: clear the in-progress field and re-check
                        // whether the newly-selected provider has its own stored key.
                        apiKeyField = ""
                        hasKey = Keychain.hasAPIKey(account: currentProvider.keychainAccount)
                    }

                    if currentProvider == .deepseek {
                        Picker("Model", selection: $deepseekModel) {
                            Text("deepseek-chat (fast)").tag("deepseek-chat")
                            Text("deepseek-reasoner (R1)").tag("deepseek-reasoner")
                        }
                        .pickerStyle(.menu)
                    }

                    Text("\(currentProvider.displayName) API key")
                        .font(.system(size: 12))
                        .foregroundColor(Color(white: 0.5))

                    HStack {
                        SecureField(hasKey ? "•••••••• (stored)" : "Paste your API key", text: $apiKeyField)
                            .textFieldStyle(.roundedBorder)

                        Button(keySaved ? "Saved!" : "Save") {
                            if Keychain.set(apiKeyField, account: currentProvider.keychainAccount) {
                                apiKeyField = ""
                                hasKey = true
                                withAnimation { keySaved = true }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                    withAnimation { keySaved = false }
                                }
                            }
                        }
                        .disabled(apiKeyField.isEmpty)
                        .focusable(false)

                        if hasKey {
                            Button("Clear") {
                                Keychain.delete(account: currentProvider.keychainAccount)
                                hasKey = false
                            }
                            .foregroundColor(.red)
                            .focusable(false)
                        }
                    }

                    HStack(spacing: 4) {
                        Text("Stored in the macOS Keychain (one key per provider).")
                        Link("Get a key", destination: URL(string: currentProvider.keyPageURL)!)
                    }
                    .font(.system(size: 11))
                    .foregroundColor(Color(white: 0.4))
                }

                section("Do Not Disturb") {
                    Toggle("Silence the app's own sounds while focusing", isOn: $dndManager.inAppDNDEnabled)
                    Toggle("Turn on DND automatically when a block starts", isOn: $dndManager.autoOnSession)

                    Divider().background(Color(white: 0.2))

                    Text("System Focus (optional)")
                        .font(.system(size: 12))
                        .foregroundColor(Color(white: 0.5))
                    TextField("Shortcuts shortcut name", text: $dndManager.systemFocusShortcutName)
                        .textFieldStyle(.roundedBorder)
                    Text("macOS doesn't let apps toggle system Focus directly. Create a Shortcut that sets a Focus, then enter its name here — it'll run when a block starts/ends. The shortcut receives \"on\" or \"off\" as input.")
                        .font(.system(size: 11))
                        .foregroundColor(Color(white: 0.4))
                }
            }
            .padding(30)
            .frame(maxWidth: 520)
        }
        .background(Color(red: 0.067, green: 0.067, blue: 0.067))
        .preferredColorScheme(.dark)
        .onAppear {
            hasKey = Keychain.hasAPIKey(account: currentProvider.keychainAccount)
        }
    }

    private var header: some View {
        HStack {
            Text("Settings")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.white)
            Spacer()
            Button("Done", action: onClose)
                .focusable(false)
        }
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Color(white: 0.45))
            content()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(white: 0.1))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(white: 0.18), lineWidth: 1))
        )
    }
}
