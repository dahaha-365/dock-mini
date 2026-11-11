import AppKit
import SwiftUI

@MainActor
final class MenuBarStatusItemController: NSObject, NSMenuDelegate {
    private let environment: AppEnvironment
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private var refreshTask: Task<Void, Never>?
    private weak var highlightedPinnedRow: PinnedWindowMenuRow?

    init(environment: AppEnvironment) {
        self.environment = environment
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        configureStatusItem()
        menu.delegate = self
        statusItem.menu = menu
        refreshMenu()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenu()
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        let row = item?.view as? PinnedWindowMenuRow
        guard row !== highlightedPinnedRow else { return }
        highlightedPinnedRow?.setHighlighted(false)
        highlightedPinnedRow = row
        row?.setHighlighted(true)
    }

    func menuDidClose(_ menu: NSMenu) {
        highlightedPinnedRow?.setHighlighted(false)
        highlightedPinnedRow = nil
    }

    private func clearPinnedRowHighlight() {
        highlightedPinnedRow?.setHighlighted(false)
        highlightedPinnedRow = nil
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        let appIcon = NSApp.applicationIconImage?.copy() as? NSImage
        appIcon?.size = NSSize(width: 18, height: 18)
        appIcon?.isTemplate = false
        button.image = appIcon
        button.toolTip = "Dock Mini"
    }

    private func refreshMenu() {
        clearPinnedRowHighlight()
        menu.removeAllItems()
        menu.addItem(NSMenuItem(
            title: text(.addActiveWindow),
            action: #selector(addActiveWindow),
            keyEquivalent: ""
        ).configured(target: self))

        if environment.pinnedWindows.isEmpty {
            menu.addItem(NSMenuItem(title: text(.noPinnedWindows), action: nil, keyEquivalent: ""))
        } else {
            menu.addItem(.separator())
            let sectionTitle = NSMenuItem(title: text(.pinnedWindows), action: nil, keyEquivalent: "")
            sectionTitle.isEnabled = false
            menu.addItem(sectionTitle)
            for window in environment.pinnedWindows {
                menu.addItem(pinnedWindowItem(window))
            }
        }

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: text(.showDockPanel), action: #selector(showDockPanel), keyEquivalent: "").configured(target: self))
        let permissionsAreAuthorized = environment.isInputMonitoringAuthorized &&
            environment.isAccessibilityAuthorized &&
            environment.isScreenRecordingAuthorized
        let permissionRetryTitle = text(.checkPermissionRetry) + (permissionsAreAuthorized ? "" : " ⚠️")
        menu.addItem(NSMenuItem(title: permissionRetryTitle, action: #selector(checkPermissionAndRetry), keyEquivalent: "").configured(target: self))
        menu.addItem(NSMenuItem(title: text(.settings), action: #selector(showSettings), keyEquivalent: ",").configured(target: self))
        menu.addItem(NSMenuItem(title: text(.quit), action: #selector(quit), keyEquivalent: "q").configured(target: self))
    }

    private func pinnedWindowItem(_ window: PinnedWindow) -> NSMenuItem {
        let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        let windowTitle = window.title ?? window.displayLabel
        let statusText = statusText(for: window)
        item.view = PinnedWindowMenuRow(
            window: window,
            title: statusText.map { "\(windowTitle) — \($0)" } ?? windowTitle,
            isAvailable: window.availability == .available,
            image: applicationIcon(for: window),
            removeTitle: text(.removeFromDock),
            onActivate: { [weak self] in self?.activate(window) },
            onRemove: { [weak self] in
                self?.environment.removePinnedWindow(id: window.id)
                self?.scheduleRefresh()
            }
        )
        return item
    }

    private func statusText(for window: PinnedWindow) -> String? {
        switch window.availability {
        case .available: nil
        case .needsReattachment: text(.chooseWindow)
        case .ownerTerminated: text(.appClosed)
        case .windowUnavailable: text(.unavailableWindow)
        }
    }

    private func applicationIcon(for window: PinnedWindow) -> NSImage {
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: window.bundleIdentifier) else {
            return NSImage(systemSymbolName: window.availability == .available ? "app" : "exclamationmark.triangle", accessibilityDescription: nil) ?? NSImage()
        }
        return NSWorkspace.shared.icon(forFile: appURL.path)
    }

    private func activate(_ window: PinnedWindow) {
        if window.availability == .needsReattachment {
            environment.beginReattachment(id: window.id)
        } else {
            environment.activate(window)
        }
    }

    private func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { @MainActor [weak self] in
            await Task.yield()
            guard !Task.isCancelled else { return }
            self?.refreshMenu()
            self?.refreshTask = nil
        }
    }

    private func text(_ key: DockStrings.Key) -> String {
        DockStrings.text(key, language: environment.configuration.language)
    }

    @objc private func addActiveWindow() { environment.addFrontmostWindow() }
    @objc private func showDockPanel() { environment.showDockPanel() }
    @objc private func checkPermissionAndRetry() { environment.refreshPermissionStatusAndRetry() }
    @objc private func showSettings() { environment.showSettings() }
    @objc private func quit() { NSApp.terminate(nil) }
}

private extension NSMenuItem {
    func configured(target: AnyObject) -> NSMenuItem {
        self.target = target
        return self
    }
}

@MainActor
private final class PinnedWindowMenuRow: NSView {
    private let activate: () -> Void
    private let remove: () -> Void
    private let title: String
    private let rowButton = NSButton()
    private let removeButton = NSButton()
    private let highlightView = NSVisualEffectView()

    init(window: PinnedWindow, title: String, isAvailable: Bool, image: NSImage, removeTitle: String, onActivate: @escaping () -> Void, onRemove: @escaping () -> Void) {
        activate = onActivate
        remove = onRemove
        self.title = title
        super.init(frame: NSRect(x: 0, y: 0, width: 340, height: 34))
        highlightView.material = .selection
        highlightView.blendingMode = .withinWindow
        highlightView.state = .active
        highlightView.isHidden = true
        highlightView.wantsLayer = true
        highlightView.layer?.cornerRadius = 5
        highlightView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(highlightView, positioned: .below, relativeTo: nil)
        NSLayoutConstraint.activate([
            highlightView.leadingAnchor.constraint(equalTo: leadingAnchor),
            highlightView.trailingAnchor.constraint(equalTo: trailingAnchor),
            highlightView.topAnchor.constraint(equalTo: topAnchor),
            highlightView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        rowButton.frame = NSRect(x: 0, y: 0, width: 340, height: 34)
        rowButton.isBordered = false
        let rowIcon = image.copy() as? NSImage ?? image
        rowIcon.size = NSSize(width: 16, height: 16)
        rowButton.image = rowIcon
        rowButton.imagePosition = .imageLeading
        rowButton.imageScaling = .scaleProportionallyDown
        rowButton.attributedTitle = NSAttributedString(
            string: title,
            attributes: [.foregroundColor: isAvailable ? NSColor.labelColor : NSColor.secondaryLabelColor]
        )
        rowButton.alignment = .left
        rowButton.font = .menuFont(ofSize: 0)
        rowButton.target = self
        rowButton.action = #selector(activateWindow)
        rowButton.setButtonType(.momentaryChange)
        rowButton.imageHugsTitle = true
        rowButton.contentTintColor = nil
        rowButton.toolTip = title
        rowButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rowButton)

        removeButton.frame = NSRect(x: 304, y: 4, width: 26, height: 26)
        removeButton.isBordered = false
        removeButton.bezelStyle = .regularSquare
        removeButton.title = "❌"
        removeButton.font = .systemFont(ofSize: 13)
        removeButton.image = nil
        removeButton.toolTip = removeTitle
        removeButton.setAccessibilityLabel(removeTitle)
        removeButton.target = self
        removeButton.action = #selector(removeWindow)
        removeButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(removeButton)

        NSLayoutConstraint.activate([
            rowButton.leadingAnchor.constraint(equalTo: leadingAnchor),
            rowButton.trailingAnchor.constraint(equalTo: removeButton.leadingAnchor, constant: -2),
            rowButton.topAnchor.constraint(equalTo: topAnchor),
            rowButton.bottomAnchor.constraint(equalTo: bottomAnchor),
            removeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            removeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            removeButton.widthAnchor.constraint(equalToConstant: 26),
            removeButton.heightAnchor.constraint(equalToConstant: 26)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func setHighlighted(_ isHighlighted: Bool) {
        guard highlightView.isHidden != !isHighlighted else { return }
        highlightView.isHidden = !isHighlighted
        rowButton.attributedTitle = NSAttributedString(
            string: title,
            attributes: [.foregroundColor: isHighlighted ? NSColor.selectedMenuItemTextColor : NSColor.labelColor]
        )
    }

    @objc private func activateWindow() { activate() }
    @objc private func removeWindow() { remove() }
}
