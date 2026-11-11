import AppKit
import SwiftUI

@MainActor
final class WindowPreviewPanel: NSPanel {
    private let hostingView: NSHostingView<WindowPreviewContent>

    init() {
        hostingView = NSHostingView(rootView: WindowPreviewContent.placeholder())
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
        let content = { (panelSize: CGSize, imageSize: CGSize) in
            WindowPreviewContent(
                image: image,
                message: message,
                showsSettingsButton: showsSettingsButton,
                imageSize: imageSize,
                panelSize: panelSize,
                appName: appName,
                windowTitle: windowTitle,
                showsWindowTitle: showsWindowTitle,
                language: language,
                onPointerEntered: onPointerEntered,
                onPointerExited: onPointerExited,
                onActivateWindow: onActivateWindow,
                onOpenScreenRecordingSettings: onOpenScreenRecordingSettings
            )
        }

        let margin = WindowPreviewGeometry.screenMargin
        let availableWidth = max(1, visibleFrame.width - margin * 2)
        let availableHeight = max(1, visibleFrame.height - margin * 2)
        let width = min(max(1, previewPanelWidth), availableWidth)

        // The layout is computed from fixed constants, and the SwiftUI content is given the exact panel size,
        // so the material always fills the panel and the image keeps the window's proportions.
        let layout = WindowPreviewGeometry.layout(
            preferredWidth: width,
            imageAspectRatio: imageAspectRatio,
            chromeHeight: WindowPreviewGeometry.chromeHeight,
            availableWidth: availableWidth,
            availableHeight: availableHeight,
            preferredHeight: previewPanelHeight
        )
        hostingView.rootView = content(
            CGSize(width: layout.panelWidth, height: layout.panelHeight),
            layout.imageSize
        )
        let rect = WindowPreviewGeometry.frame(
            dockFrame: dockFrame,
            visibleFrame: visibleFrame,
            edge: edge,
            preferredWidth: layout.panelWidth,
            imageAspectRatio: imageAspectRatio,
            preferredHeight: layout.panelHeight,
            anchorFrame: anchorFrame
        )
        setFrame(rect, display: true)
        orderFrontRegardless()
    }

    var onPointerEntered: (() -> Void)?
    var onPointerExited: (() -> Void)?

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

struct WindowPreviewContent: View {
    let image: CGImage?
    let message: String?
    let showsSettingsButton: Bool
    let imageSize: CGSize
    let panelSize: CGSize
    let appName: String?
    let windowTitle: String?
    let showsWindowTitle: Bool
    let language: DockLanguage
    let onPointerEntered: () -> Void
    let onPointerExited: () -> Void
    let onActivateWindow: () -> Void
    let onOpenScreenRecordingSettings: () -> Void

    static func placeholder() -> WindowPreviewContent {
        WindowPreviewContent(
            image: nil,
            message: DockStrings.text(.loadingPreview, language: .englishUS),
            showsSettingsButton: false,
            imageSize: CGSize(width: 320, height: 180),
            panelSize: CGSize(width: 340, height: 180 + WindowPreviewGeometry.chromeHeight),
            appName: nil,
            windowTitle: nil,
            showsWindowTitle: true,
            language: .englishUS,
            onPointerEntered: {},
            onPointerExited: {},
            onActivateWindow: {},
            onOpenScreenRecordingSettings: {}
        )
    }

    var body: some View {
        VStack(spacing: WindowPreviewGeometry.headerSpacing) {
            VStack(spacing: 2) {
                if let appName {
                    Text(appName)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                if let windowTitle, !windowTitle.isEmpty {
                    Text(windowTitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(width: panelSize.width - 2 * WindowPreviewGeometry.contentPadding, height: WindowPreviewGeometry.headerAreaHeight)
            .clipped()
            Group {
                if let image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: imageSize.width, height: imageSize.height)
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
                    .frame(width: imageSize.width, height: imageSize.height)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(WindowPreviewGeometry.contentPadding)
        .frame(width: panelSize.width, height: panelSize.height)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { inside in
            if inside { onPointerEntered() } else { onPointerExited() }
        }
    }
}
