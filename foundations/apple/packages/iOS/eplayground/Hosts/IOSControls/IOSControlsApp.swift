import SwiftUI
import EIosKit

/// 独立公开产品消费示例，不依赖 ADBox、MacUI 或业务服务。
@main
struct IOSControlsApp: App {
    var body: some Scene { WindowGroup { IOSControlsShowcase() } }
}

private struct IOSControlsShowcase: View {
    @State private var theme = EThemeManager.shared
    @State private var useAlternateBrand = false
    @State private var toast = EToastCenter()
    @State private var name = ""
    @State private var password = ""
    @State private var search = ""
    @State private var enabled = true
    @State private var busy = false
    @State private var actionCount = 0
    @State private var selected: Int? = nil
    @State private var segment = 0
    @State private var showThirdOption = true
    @State private var failure = false
    @State private var phase = ETaskPhase.running
    @State private var progress = 0.25
    @State private var contentState = EContentState.empty
    @State private var showAlert = false
    @State private var showConfirm = false
    @State private var dialogError: String?
    @State private var confirmCount = 0
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            EForm {
                if ProcessInfo.processInfo.arguments.contains("--dialogs-preview") {
                    dialogs
                } else if ProcessInfo.processInfo.arguments.contains("--feedback-preview") {
                    feedback
                } else {
                appearance
                controls
                selection
                fields
                feedback
                dialogs
                combinations
                }
            }
            .navigationTitle("iOS Controls")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { nameFocused = false }
                }
            }
        }
        .eToast(toast)
        .eControlTheme(useAlternateBrand ? alternateTheme : .standard)
        .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("--feedback-dark") ? .dark : theme.preferredColorScheme)
        .onAppear { theme.applyOnLaunch() }
    }

    private var appearance: some View {
        ECard {
            VStack(alignment: .leading) {
                Text("Appearance").font(.headline)
                EToggle(isOn: $useAlternateBrand) { Text("Alternate brand") }
                    .accessibilityIdentifier("showcase.alternateBrand")
                EActionGroup {
                    EButton("System") { theme.mode = .system }
                    EButton("Light") { theme.mode = .light }
                    EButton("Dark") { theme.mode = .dark }
                }
            }
        }
    }

    private var controls: some View {
        ECard {
            VStack(alignment: .leading) {
                Text("Actions").font(.headline)
                EToggle(isOn: $busy) { Text("Busy state") }
                Text("Action count: \(actionCount)")
                    .accessibilityIdentifier("showcase.actionCount")
                    .accessibilityValue(Text(verbatim: String(actionCount)))
                EActionGroup {
                    EButton("Primary action", emphasis: .primary, isBusy: busy) {
                        actionCount += 1
                        toast.show("Action completed", tone: .success)
                    }
                    .accessibilityIdentifier("showcase.primary")
                    EButton("Secondary action", emphasis: .secondary, isBusy: busy) {}
                    EButton("Plain action") {}
                    EButton("Dangerous action", role: .destructive) {
                        toast.show("No data was deleted", tone: .warning)
                    }
                    EButton("Disabled action") {}.disabled(true)
                }
                HStack {
                    EButton("Add item", systemImage: "plus", iconOnly: true) { actionCount += 1 }
                        .accessibilityIdentifier("showcase.addItem")
                    EDropdown("More actions", systemImage: "circle-ellipsis") {
                        EAction("First action") { toast.show("First action completed", tone: .success) }
                            .accessibilityIdentifier("showcase.firstMenuAction")
                        EAction("Disabled action") {}.disabled(true)
                        Divider()
                        EAction("Dangerous action", role: .destructive) {}
                    }
                    .accessibilityIdentifier("showcase.moreActions")
                    EButton("Retry", systemImage: "refresh-cw") { actionCount += 1 }
                        .accessibilityIdentifier("showcase.retryAction")
                }
            }
        }
    }

    private var selection: some View {
        ECard {
            VStack(alignment: .leading) {
                Text("Selection").font(.headline)
                EDropdown("Choose an option", selection: $selected, options: [
                    EDropdownOption<Int?>(nil, "No selection"),
                    EDropdownOption<Int?>(1, "First option"),
                    EDropdownOption<Int?>(2, "Disabled option", disabled: true),
                ] + (showThirdOption ? [EDropdownOption<Int?>(3, "Third option")] : []))
                EToggle(isOn: $showThirdOption) { Text("Include third option") }
                if selected == 3 && !showThirdOption {
                    ETag(Text("The current option was removed. Choose another option."), tone: .warning, icon: "triangle-alert")
                }
                ESegmented("Segment", selection: $segment) {
                    Text("First").tag(0)
                    Text("Second").tag(1)
                }
                .accessibilityIdentifier("showcase.segment")
                Text("Selected segment: \(segment)")
                    .accessibilityIdentifier("showcase.segmentValue")
                    .accessibilityValue(Text(verbatim: String(segment)))
            }
        }
    }

    private var fields: some View {
        VStack(alignment: .leading) {
            Text("Fields").font(.headline)
            EField(Text("Name"), hint: Text("Whitespace is preserved"), error: failure ? Text("Enter a value before saving") : nil) {
                EInput(Text("Name"), text: $name, isInvalid: failure)
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .onSubmit { nameFocused = false }
                    .accessibilityIdentifier("showcase.name")
            }
            Text(verbatim: name)
                .accessibilityIdentifier("showcase.nameValue")
            EInput(Text("Password"), text: $password, type: .password).textContentType(.newPassword)
            EInput(Text("Search"), text: $search, type: .search, clearTitle: Text("Clear search"))
            EInput(Text("Read only"), text: .constant("Original value")).disabled(true)
            EActionGroup {
                EButton("Save", emphasis: .primary) {
                    nameFocused = false
                    failure = name.isEmpty
                    if !failure { toast.show("Saved", tone: .success) }
                }
                EButton("Cancel") { nameFocused = false }
            }
        }
    }

    private var feedback: some View {
        ECard {
            VStack(alignment: .leading) {
                Text("Feedback").font(.headline)
                EFeedbackCenter(contacts: [
                    .email("help@example.com"),
                    .discord(URL(string: "https://discord.com")!),
                    .qqGroup("123456789"),
                    .wechat("AppSupport")
                ])
                ForEach(EStatusTone.allCases, id: \.self) { tone in
                    ETag(Text(verbatim: tone.rawValue), tone: tone,
                         icon: tone == .neutral || tone == .primary ? nil : tone.symbolName)
                }
                EButton("Operation failed") { toast.show("Connection lost", tone: .error, systemImage: "wifi-off") }
                    .accessibilityIdentifier("showcase.errorToast")
                EButton("Copied") { toast.show("Copied", tone: .success) }
                    .accessibilityIdentifier("showcase.copyToast")
                taskProgress
                Slider(value: $progress, in: 0...1)
                EButton("Confirm cancellation") { phase = .cancelled }
                EButton("Restart task") { phase = .running }
                EProgress(Text("Indeterminate task"), phase: .running)
            }
        }
    }

    private var dialogs: some View {
        ECard {
            VStack(alignment: .leading) {
                Text("Dialogs").font(.headline)
                EButton("Show alert") { showAlert = true }
                    .accessibilityIdentifier("showcase.alert")
                    .eAlert("Information", isPresented: $showAlert) {
                        Button("Got it", role: .cancel) {}
                    } message: { Text("Changes remain local to this demonstration") }
                EButton("Show confirmation") { showConfirm = true }
                    .accessibilityIdentifier("showcase.confirm")
                    .eAlert("Delete item?", isPresented: $showConfirm) {
                        Button("Cancel", role: .cancel) {}
                        Button("Delete", role: .destructive) { confirmCount += 1 }
                    } message: { Text("This action cannot be undone.") }
                EButton("Show error alert") { dialogError = "server.error.key" }
                    .accessibilityIdentifier("showcase.errorAlert")
                    .eAlert(Text("Failure"), error: $dialogError, dismissTitle: Text("Got it"))
                Text(verbatim: String(confirmCount))
                    .accessibilityIdentifier("showcase.confirmCount")
                    .accessibilityValue(Text(verbatim: String(confirmCount)))
                Text(verbatim: String(showAlert))
                    .accessibilityIdentifier("showcase.alertPresented")
                    .accessibilityValue(Text(verbatim: String(showAlert)))
                Text(verbatim: String(showConfirm))
                    .accessibilityIdentifier("showcase.confirmPresented")
                    .accessibilityValue(Text(verbatim: String(showConfirm)))
                Text(verbatim: String(dialogError != nil))
                    .accessibilityIdentifier("showcase.errorPresent")
                    .accessibilityValue(Text(verbatim: String(dialogError != nil)))
            }
        }
    }

    private var combinations: some View {
        ECard {
            VStack(alignment: .leading) {
                Text("Compositions").font(.headline)
                ESettingsRow.toggle(Text("Preference"), detail: Text("Changes remain local to this demonstration"), isOn: $enabled)
                ELabelValue { Text("Original text") } value: { Text(verbatim: name) }
                EDropdown("Content state", selection: $contentState, options: [
                    EDropdownOption(EContentState.idle, Text("Idle")),
                    EDropdownOption(EContentState.loading, Text("Loading")),
                    EDropdownOption(EContentState.success, Text("Success")),
                    EDropdownOption(EContentState.empty, Text("Empty")),
                    EDropdownOption(EContentState.failure, Text("Failure")),
                ])
                EStateView(contentState, title: Text("Explicit content state"), detail: Text("The component never infers success from the data")) {
                    EButton("Retry") { contentState = .loading }
                }
            }
        }
    }

    private var taskTitle: Text {
        switch phase {
        case .running: Text("Task is running")
        case .cancelling: Text("Cancellation requested")
        case .cancelled: Text("Task was cancelled")
        case .succeeded: Text("Task succeeded")
        case .failed: Text("Task failed")
        }
    }

    @ViewBuilder private var taskProgress: some View {
        if EProgressValue(progress) != nil {
            EProgress(taskTitle, progress: progress, phase: phase, onCancel: { phase = .cancelling })
        } else {
            EStateView(.failure, title: Text("Invalid progress"))
        }
    }

    private var alternateTheme: EControlTheme {
        var theme = EControlTheme(accent: EAccentColors(
            light: .indigo, onLight: .white, dark: .cyan, onDark: .black,
            highContrastLight: .black, onHighContrastLight: .white,
            highContrastDark: .white, onHighContrastDark: .black
        ))
        theme.size.action = 54
        return theme
    }
}
