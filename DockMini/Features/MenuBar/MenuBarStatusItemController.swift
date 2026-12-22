import AppKit
import SwiftUI

@MainActor
final class MenuBarStatusItemController: NSObject, NSMenuDelegate {
    private let environment: AppEnvironment
    private let statusItem: NSStatusItem
    private let menu: NSMenu = {
        let menu = NSMenu()
        // Items with custom views have no action, so auto-enabling would disable them and block highlighting.
        menu.autoenablesItems = false
        return menu
    }()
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
        // The menu lists pinned windows, so its content is refreshed while it opens instead of on a timer.
        environment.refreshPinnedContent { [weak self] in
            self?.scheduleRefresh()
        }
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
        let templateURL = Bundle.main.url(
            forResource: "DockMini-Template@2x",
            withExtension: "png",
            subdirectory: "MenuBar"
        )
        let statusIcon = templateURL.flatMap(NSImage.init(contentsOf:))
            ?? (NSApp.applicationIconImage?.copy() as? NSImage)
        statusIcon?.size = NSSize(width: 18, height: 18)
        statusIcon?.isTemplate = templateURL != nil
        button.image = statusIcon
        button.toolTip = "Dock Mini"
    }

    private func refreshMenu() {
        clearPinnedRowHighlight()
        menu.removeAllItems()
        menu.addItem(NSMenuItem(title: text(.showDockPanel), action: #selector(showDockPanel), keyEquivalent: "").configured(target: self))

        let shortcut = environment.configuration.pinShortcut
        let addItem = NSMenuItem(
            title: text(.addActiveWindow),
            action: #selector(addActiveWindow),
            keyEquivalent: shortcut.menuKeyEquivalent ?? ""
        ).configured(target: self)
        addItem.keyEquivalentModifierMask = shortcut.menuKeyEquivalent == nil ? [] : shortcut.menuModifierFlags
        if shortcut.isEnabled, shortcut.menuKeyEquivalent == nil {
            addItem.title = "\(text(.addActiveWindow))  \(shortcut.displayName)"
        }
        menu.addItem(addItem)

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
        menu.addItem(NSMenuItem(title: text(.settings), action: #selector(showSettings), keyEquivalent: ",").configured(target: self))
        menu.addItem(NSMenuItem(title: text(.quit), action: #selector(quit), keyEquivalent: "q").configured(target: self))
    }

    private func pinnedWindowItem(_ window: PinnedWindow) -> NSMenuItem {
        let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        let windowTitle = window.title ?? window.displayLabel
        let statusText = statusText(for: window)
        item.view = PinnedWindowMenuRow(
            title: windowTitle,
            status: statusText,
            image: applicationIcon(for: window),
            removeTitle: text(.removeFromDock),
            onActivate: { [weak self] in self?.activate(window) },
            onRemove: { [weak self] in
                self?.environment.removePinnedWindow(id: window.id)
                self?.scheduleRefresh()
            }
        )
        item.isEnabled = true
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
            let name = window.availability == .available ? "app" : "exclamationmark.triangle"
            return SymbolImageCache.image(named: name) ?? NSImage()
        }
        return AppIconCache.icon(forBundleIdentifier: window.bundleIdentifier)
            ?? NSWorkspace.shared.icon(forFile: appURL.path)
    }

    private func activate(_ window: PinnedWindow) {
        switch window.availability {
        case .needsReattachment, .ownerTerminated:
            // Close the menu before the modal chooser opens; otherwise the dialog is shown behind the menu.
            menu.cancelTracking()
            DispatchQueue.main.async { [weak self] in
                self?.environment.beginReattachment(id: window.id)
            }
        case .available, .windowUnavailable:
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
    @objc private func showSettings() { environment.showSettings() }
    @objc private func quit() { NSApp.terminate(nil) }
}

private extension NSMenuItem {
    func configured(target: AnyObject) -> NSMenuItem {
        self.target = target
        return self
    }
}

/// A native-style menu item: 22 pt row, leading icon, title, secondary status text, and a remove
/// button that appears only while the row is highlighted, as in system menus.
private final class PinnedWindowMenuRow: NSView {
    private static let rowHeight: CGFloat = 22
    private static let rowWidth: CGFloat = 300

    private let activate: () -> Void
    private let remove: () -> Void
    private let title: String
    private let status: String?
    private let rowButton = NSButton()
    private let removeButton = NSButton()
    private let highlightView = NSView()
    private var isHighlighted = false

    init(title: String, status: String?, image: NSImage, removeTitle: String, onActivate: @escaping () -> Void, onRemove: @escaping () -> Void) {
        activate = onActivate
        remove = onRemove
        self.title = title
        self.status = status
        super.init(frame: NSRect(x: 0, y: 0, width: Self.rowWidth, height: Self.rowHeight))

        highlightView.wantsLayer = true
        highlightView.layer?.cornerRadius = 4
        highlightView.isHidden = true
        highlightView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(highlightView)

        let rowIcon = image.copy() as? NSImage ?? image
        rowIcon.size = NSSize(width: 16, height: 16)
        rowButton.image = rowIcon
        rowButton.imagePosition = .imageLeading
        rowButton.imageHugsTitle = true
        rowButton.isBordered = false
        rowButton.alignment = .left
        rowButton.setButtonType(.momentaryChange)
        rowButton.target = self
        rowButton.action = #selector(activateWindow)
        rowButton.toolTip = title
        rowButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rowButton)

        let removeImage = SymbolImageCache.image(named: "xmark.circle.fill")
        removeButton.image = removeImage?.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 13, weight: .regular))
        removeButton.isBordered = false
        removeButton.imagePosition = .imageOnly
        removeButton.isHidden = true
        removeButton.toolTip = removeTitle
        removeButton.setAccessibilityLabel(removeTitle)
        removeButton.target = self
        removeButton.action = #selector(removeWindow)
        removeButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(removeButton)

        NSLayoutConstraint.activate([
            highlightView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 5),
            highlightView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -5),
            highlightView.topAnchor.constraint(equalTo: topAnchor),
            highlightView.bottomAnchor.constraint(equalTo: bottomAnchor),
            rowButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            rowButton.trailingAnchor.constraint(lessThanOrEqualTo: removeButton.leadingAnchor, constant: -4),
            rowButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            removeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            removeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            removeButton.widthAnchor.constraint(equalToConstant: 16),
            removeButton.heightAnchor.constraint(equalToConstant: 16)
        ])
        renderTitle()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: NSSize {
        NSSize(width: Self.rowWidth, height: Self.rowHeight)
    }

    func setHighlighted(_ highlighted: Bool) {
        guard isHighlighted != highlighted else { return }
        isHighlighted = highlighted
        highlightView.isHidden = !highlighted
        removeButton.isHidden = !highlighted
        if highlighted {
            effectiveAppearance.performAsCurrentDrawingAppearance {
                highlightView.layer?.backgroundColor = NSColor.selectedContentBackgroundColor.cgColor
            }
        }
        renderTitle()
    }

    private func renderTitle() {
        let primary: NSColor = isHighlighted ? .selectedMenuItemTextColor : .labelColor
        let secondary: NSColor = isHighlighted ? .selectedMenuItemTextColor : .secondaryLabelColor
        let text = NSMutableAttributedString(string: title, attributes: [
            .foregroundColor: status == nil ? primary : secondary,
            .font: NSFont.menuFont(ofSize: 0)
        ])
        if let status {
            text.append(NSAttributedString(string: "  " + status, attributes: [
                .foregroundColor: secondary,
                .font: NSFont.menuFont(ofSize: NSFont.smallSystemFontSize)
            ]))
        }
        rowButton.attributedTitle = text
        // The remove action is destructive, so its button is red in the row it appears in.
        removeButton.contentTintColor = isHighlighted ? .systemRed : .tertiaryLabelColor
    }

    @objc private func activateWindow() { activate() }
    @objc private func removeWindow() { remove() }
}
