import AppKit
import SwiftUI

@MainActor
final class WindowPreviewPanel: NSPanel {
    private let hostingView: NSHostingView<WindowPreviewContent>

    init() {
        hostingView = NSHostingView(rootView: WindowPreviewContent.placeholder())
        // The panel's frame alone decides its size. Without this, the hosting view's content sizing can keep the
        // window at its previous, larger size, leaving an empty area when the preview gets shorter.
        hostingView.sizingOptions = []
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
        let layout = WindowPreviewGeometry.layout(
            panelWidth: previewPanelWidth,
            imageAspectRatio: imageAspectRatio,
            availableWidth: availableWidth,
            availableHeight: availableHeight,
            fixedPanelHeight: previewPanelHeight
        )
        hostingView.rootView = content(layout.panelSize, layout.imageSize)
        let rect = WindowPreviewGeometry.frame(
            dockFrame: dockFrame,
            visibleFrame: visibleFrame,
            edge: edge,
            panelSize: layout.panelSize,
            anchorFrame: anchorFrame
        )
        if isVisible && frame != rect {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = WindowPreviewGeometry.transitionDuration
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                animator().setFrame(rect, display: true)
            }
        } else {
            setFrame(rect, display: true)
        }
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
                        .aspectRatio(contentMode: .fit)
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
            // Keep this region exactly the size computed for the image. Expanding it to all remaining
            // space leaves material-colored bars around portrait or otherwise height-constrained previews.
            .frame(width: imageSize.width, height: imageSize.height)
        }
        .padding(WindowPreviewGeometry.contentPadding)
        .frame(width: panelSize.width, height: panelSize.height)
        .animation(.easeInOut(duration: WindowPreviewGeometry.transitionDuration), value: panelSize)
        .animation(.easeInOut(duration: WindowPreviewGeometry.transitionDuration), value: imageSize)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { inside in
            if inside { onPointerEntered() } else { onPointerExited() }
        }
    }
}
