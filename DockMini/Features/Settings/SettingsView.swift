import SwiftUI

struct SettingsView: View {
    let minimumContentHeight: CGFloat

    @EnvironmentObject private var environment: AppEnvironment
    @State private var isRecordingPinShortcut = false

    var body: some View {
        Form {
            Section(t(.generalSection)) {
                Picker(t(.language), selection: Binding(
                    get: { environment.configuration.language },
                    set: { language in
                        var next = environment.configuration
                        next.language = language
                        environment.updateConfiguration(next)
                    }
                )) {
                    ForEach(DockLanguageMatcher.pickerOrder(systemMatch: DockLanguageMatcher.systemMatch)) { language in
                        Text(language.displayName).tag(language)
                    }
                }
                Toggle(t(.launchAtLogin), isOn: Binding(
                    get: { environment.launchAtLoginState.isOn },
                    set: { environment.setLaunchAtLoginEnabled($0) }
                ))
                if environment.launchAtLoginState == .requiresApproval {
                    Text(t(.launchAtLoginApproval))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button(t(.openSettings)) {
                        environment.openLoginItemsSettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                if environment.launchAtLoginFailed || environment.launchAtLoginState == .notFound {
                    Text(t(.launchAtLoginFailed))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section(t(.dockLayoutSection)) {
                Picker(t(.dockEdge), selection: Binding(
                    get: { environment.configuration.edge },
                    set: { edge in
                        var next = environment.configuration
                        next.edge = edge
                        environment.updateConfiguration(next)
                    }
                )) {
                    Text(t(.left)).tag(DockEdge.left)
                    Text(t(.right)).tag(DockEdge.right)
                    Text(t(.bottom)).tag(DockEdge.bottom)
                }
                .pickerStyle(.segmented)
                slider(t(.dockLength), keyPath: \.dockLength, range: DockConfiguration.dockLengthRange, unit: "pt")
                slider(t(.thickness), keyPath: \.thickness, range: DockConfiguration.thicknessRange, unit: "pt")
                slider(t(.itemSpacing), keyPath: \.itemSpacing, range: DockConfiguration.itemSpacingRange, unit: "pt")
                Toggle(t(.showWindowTitles), isOn: Binding(
                    get: { environment.configuration.showsWindowTitles },
                    set: { showsTitles in
                        var next = environment.configuration
                        next.showsWindowTitles = showsTitles
                        environment.updateConfiguration(next)
                    }
                ))
                Text(t(.resizeHelp))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section(t(.previewSection)) {
                Picker(t(.windowPreview), selection: Binding(
                    get: { environment.configuration.previewMode },
                    set: { mode in
                        var next = environment.configuration
                        next.previewMode = mode
                        environment.updateConfiguration(next)
                    }
                )) {
                    Text(t(.livePreview)).tag(WindowPreviewMode.live)
                    Text(t(.captureWhenPinned)).tag(WindowPreviewMode.pinnedSnapshot)
                    Text(t(.disabled)).tag(WindowPreviewMode.disabled)
                }
                if environment.configuration.previewMode == .disabled {
                    Text(t(.previewOffHelp))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(t(.snapshotHelp))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    slider(t(.previewPanelSize), keyPath: \.previewPanelWidth, range: DockConfiguration.previewPanelWidthRange, unit: "pt")
                    Toggle(t(.automaticPreviewHeight), isOn: Binding(
                        get: { environment.configuration.automaticallySizesPreviewHeight },
                        set: { automatic in
                            var next = environment.configuration
                            next.automaticallySizesPreviewHeight = automatic
                            environment.updateConfiguration(next)
                        }
                    ))
                    if !environment.configuration.automaticallySizesPreviewHeight {
                        slider(t(.previewPanelHeight), keyPath: \.previewPanelHeight, range: DockConfiguration.previewPanelHeightRange, unit: "pt")
                    }
                }
            }

            Section(t(.autoHideSection)) {
                Toggle(t(.automaticallyHide), isOn: Binding(
                    get: { environment.configuration.autoHide },
                    set: { autoHide in
                        var next = environment.configuration
                        next.autoHide = autoHide
                        environment.updateConfiguration(next)
                    }
                ))
                slider(t(.revealStrip), keyPath: \.revealStrip, range: DockConfiguration.revealStripRange, unit: "pt")
                slider(t(.hideDelay), keyPath: \.hideDelay, range: DockConfiguration.hideDelayRange, unit: "s")
            }

            Section(t(.windowPinning)) {
                HStack {
                    Text(t(.pinShortcut))
                    Spacer()
                    if environment.configuration.pinShortcut.isEnabled {
                        Text(environment.configuration.pinShortcut.displayName)
                            .font(.system(.body, design: .monospaced))
                        switch environment.pinShortcutRegistration {
                        case .conflict:
                            Text("⚠️")
                                .help(t(.shortcutConflict))
                                .accessibilityLabel(t(.shortcutConflict))
                        case .failed:
                            Text("⚠️")
                                .help(t(.shortcutUnavailable))
                                .accessibilityLabel(t(.shortcutUnavailable))
                        case .registered, .disabled:
                            EmptyView()
                        }
                    } else {
                        Text(t(.disabled))
                            .foregroundStyle(.secondary)
                    }
                }
                HStack {
                    Button(isRecordingPinShortcut ? t(.pressShortcut) : t(.recordShortcut)) {
                        isRecordingPinShortcut.toggle()
                    }
                    .help(isRecordingPinShortcut ? t(.pressShortcut) : t(.recordShortcut))
                    ShortcutRecorder(isRecording: $isRecordingPinShortcut) { shortcut in
                        updatePinShortcut(shortcut)
                    }
                    .frame(width: 1, height: 1)
                    Button(t(.disabled)) {
                        updatePinShortcut(.disabled)
                        isRecordingPinShortcut = false
                    }
                    .disabled(!environment.configuration.pinShortcut.isEnabled)
                }
                Text(environment.dragMonitorStatus.localizedMessage(language: environment.configuration.language))
                    .foregroundStyle(.secondary)
            }

            Section(t(.permissionsSection)) {
                Text(t(.permissionPromptHelp))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 4) {
                    Text("\(t(.permissionClientPath)):")
                    Text(Bundle.main.bundleURL.path)
                        .textSelection(.enabled)
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
                permissionRow(
                    t(.inputMonitoring),
                    isAuthorized: environment.isInputMonitoringAuthorized,
                    request: environment.requestInputMonitoringPermission,
                    openSettings: environment.openInputMonitoringSettings,
                    showSettingsWhenAuthorized: true,
                    authorizedLabel: t(.processAuthorized)
                )
                permissionRow(
                    t(.accessibility),
                    isAuthorized: environment.isAccessibilityAuthorized,
                    request: environment.requestAccessibilityPermission,
                    openSettings: environment.openAccessibilitySettings,
                    showSettingsWhenAuthorized: true
                )
                permissionRow(
                    t(.screenRecording),
                    isAuthorized: environment.isScreenRecordingAuthorized,
                    request: environment.requestScreenRecordingPermission,
                    openSettings: environment.openScreenRecordingSettings
                )
                if !(environment.isInputMonitoringAuthorized && environment.isAccessibilityAuthorized && environment.isScreenRecordingAuthorized) {
                    Text(t(.restartForPermissions))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button(t(.restartDockMini)) {
                        environment.restartDockMini()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                if let permissionPromptHint = environment.permissionPromptHint {
                    Label(String(format: t(.promptNotShownHint), t(permissionPromptHint.labelKey)), systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button(t(.refreshStatus)) {
                    environment.refreshPermissionStatusAndRetry()
                }
            }

            Section(t(.savedWindows)) {
                Toggle(t(.restoreSavedWindows), isOn: Binding(
                    get: { environment.isPinnedPersistenceEnabled },
                    set: { environment.setPinnedPersistenceEnabled($0) }
                ))
                Text(t(.savedWindowsHelp))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button(t(.clearSavedWindows)) {
                    environment.clearSavedWindows()
                }
                Button(t(.copyDiagnostics)) {
                    environment.copyDiagnosticsWithConsent()
                }
            }
            Section {
                SettingsAboutView()
                    .frame(height: 88)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                    .listRowBackground(Color.clear)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 500, idealWidth: 560, minHeight: minimumContentHeight)
        .modifier(SettingsScrollBounceBehavior())
        .onChange(of: isRecordingPinShortcut) { isRecording in
            environment.setPinShortcutRecording(isRecording)
        }
        .onAppear {
            environment.refreshPermissionStatusAndRetry()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            environment.refreshPermissionStatusAndRetry()
        }
    }

    private func permissionRow(
        _ title: String,
        isAuthorized: Bool,
        request: @escaping () -> Void,
        openSettings: @escaping () -> Void,
        showSettingsWhenAuthorized: Bool = false,
        authorizedLabel: String? = nil
    ) -> some View {
        HStack {
            Text(title)
            Spacer()
            Label(isAuthorized ? (authorizedLabel ?? t(.authorized)) : t(.notAuthorized), systemImage: isAuthorized ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(isAuthorized ? .green : .secondary)
            if !isAuthorized {
                Button(t(.request)) { request() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            if !isAuthorized || showSettingsWhenAuthorized {
                Button(t(.openSettings)) { openSettings() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    private func slider(
        _ title: String,
        keyPath: WritableKeyPath<DockConfiguration, Double>,
        range: ClosedRange<Double>,
        unit: String
    ) -> some View {
        HStack {
            Text(title)
            Slider(
                value: Binding(
                    get: { environment.configuration[keyPath: keyPath] },
                    set: { value in
                        var next = environment.configuration
                        next[keyPath: keyPath] = value
                        environment.updateConfiguration(next)
                    }
                ),
                in: range
            )
            Text(valueLabel(environment.configuration[keyPath: keyPath], unit: unit))
                .monospacedDigit()
                .frame(width: 62, alignment: .trailing)
        }
    }

    private func valueLabel(_ value: Double, unit: String) -> String {
        unit == "s" ? String(format: "%.1f s", value) : "\(Int(value)) \(unit)"
    }

    private func updatePinShortcut(_ shortcut: PinShortcut) {
        var next = environment.configuration
        next.pinShortcut = shortcut
        environment.updateConfiguration(next)
    }

    private func t(_ key: DockStrings.Key) -> String {
        DockStrings.text(key, language: environment.configuration.language)
    }
}

private struct SettingsScrollBounceBehavior: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 13.3, *) {
            content.scrollBounceBehavior(.basedOnSize)
        } else {
            content
        }
    }
}
