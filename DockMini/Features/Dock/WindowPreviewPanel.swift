import AppKit
import SwiftUI

@MainActor
final class WindowPreviewPanel: NSPanel {
    private let hostingView: NSHostingView<WindowPreviewContent>

    init() {
        hostingView = NSHostingView(rootView: WindowPreviewContent(
            image: nil,
            message: DockStrings.text(.loadingPreview, language: .englishUS),
            showsSettingsButton: false,
            imageAspectRatio: 16.0 / 9.0,
            appName: nil,
            windowTitle: nil,
            showsWindowTitle: true,
            language: .englishUS,
            onPointerEntered: {},
            onPointerExited: {},
            onActivateWindow: {},
            onOpenScreenRecordingSettings: {}
        ))
        super.init(
            contentRect: CGRect(x: 0, y: 0, width: 340, height: 220),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.layer?.masksToBounds = true
        hostingView.layer?.cornerRadius = 12
        contentView = hostingView
    }

    func update(
        image: CGImage?,
        message: String?,
        showsSettingsButton: Bool,
        imageAspectRatio: Double,
        previewPanelWidth: Double,
        previewPanelHeight: Double?,
        appName: String?,
        windowTitle: String?,
        showsWindowTitle: Bool,
        contentChromeHeight: Double,
        language: DockLanguage,
        dockFrame: CGRect,
        anchorFrame: CGRect?,
        visibleFrame: CGRect,
        edge: DockEdge,
        onPointerEntered: @escaping () -> Void,
        onPointerExited: @escaping () -> Void,
        onActivateWindow: @escaping () -> Void,
        onOpenScreenRecordingSettings: @escaping () -> Void
    ) {
        hostingView.rootView = WindowPreviewContent(
            image: image,
            message: message,
            showsSettingsButton: showsSettingsButton,
            imageAspectRatio: WindowPreviewGeometry.normalizedAspectRatio(imageAspectRatio),
            appName: appName,
            windowTitle: windowTitle,
            showsWindowTitle: showsWindowTitle,
            language: language,
            onPointerEntered: { [weak self] in
                self?.onPointerEntered?()
            },
            onPointerExited: { [weak self] in
                self?.onPointerExited?()
            },
            onActivateWindow: onActivateWindow,
            onOpenScreenRecordingSettings: onOpenScreenRecordingSettings
        )
        let rect = WindowPreviewGeometry.frame(
            dockFrame: dockFrame,
            visibleFrame: visibleFrame,
            edge: edge,
            preferredWidth: previewPanelWidth,
            imageAspectRatio: imageAspectRatio,
            preferredHeight: previewPanelHeight,
            anchorFrame: anchorFrame,
            chromeHeight: contentChromeHeight
        )
        setFrame(rect, display: true)
        orderFrontRegardless()
    }

    var onPointerEntered: (() -> Void)?
    var onPointerExited: (() -> Void)?

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private struct WindowPreviewContent: View {
    let image: CGImage?
    let message: String?
    let showsSettingsButton: Bool
    let imageAspectRatio: Double
    let appName: String?
    let windowTitle: String?
    let showsWindowTitle: Bool
    let language: DockLanguage
    let onPointerEntered: () -> Void
    let onPointerExited: () -> Void
    let onActivateWindow: () -> Void
    let onOpenScreenRecordingSettings: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            if let appName {
                VStack(spacing: 2) {
                    Text(appName)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    if let windowTitle, !windowTitle.isEmpty {
                        Text(windowTitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(imageAspectRatio, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.clear)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onActivateWindow)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "macwindow")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text(message ?? DockStrings.text(.previewUnavailable, language: language))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if showsSettingsButton {
                        Button(DockStrings.text(.screenRecordingSettings, language: language), action: onOpenScreenRecordingSettings)
                            .buttonStyle(.borderless)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { inside in
            if inside { onPointerEntered() } else { onPointerExited() }
        }
    }
}
