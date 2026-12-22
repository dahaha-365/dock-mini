import AppKit
import SwiftUI

/// Observable state of the preview panel.
///
/// The panel updates its content many times per second while a live preview streams, so the
/// content is driven by published values instead of rebuilding the SwiftUI tree for every frame.
final class WindowPreviewContentModel: ObservableObject {
    @Published var image: CGImage?
    @Published var message: String?
    @Published var showsSettingsButton = false
    @Published var imageSize = CGSize(width: 320, height: 180)
    @Published var panelSize = CGSize(width: 340, height: 180 + WindowPreviewGeometry.chromeHeight)
    @Published var appName: String?
    @Published var windowTitle: String?
    @Published var showsWindowTitle = true
    @Published var language: DockLanguage = .englishUS

    var onPointerEntered: () -> Void = {}
    var onPointerExited: () -> Void = {}
    var onActivateWindow: () -> Void = {}
    var onOpenScreenRecordingSettings: () -> Void = {}
}

@MainActor
final class WindowPreviewPanel: NSPanel {
    private let model: WindowPreviewContentModel
    private let hostingView: NSHostingView<WindowPreviewContent>

    init() {
        let model = WindowPreviewContentModel()
        self.model = model
        hostingView = NSHostingView(rootView: WindowPreviewContent(model: model))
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
        model.image = image
        model.message = message
        model.showsSettingsButton = showsSettingsButton
        model.imageSize = layout.imageSize
        model.panelSize = layout.panelSize
        model.appName = appName
        model.windowTitle = windowTitle
        model.showsWindowTitle = showsWindowTitle
        model.language = language
        model.onPointerEntered = onPointerEntered
        model.onPointerExited = onPointerExited
        model.onActivateWindow = onActivateWindow
        model.onOpenScreenRecordingSettings = onOpenScreenRecordingSettings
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

    /// Releases the captured frame and the message while the panel stays hidden.
    ///
    /// A preview still is about 1.2 MB, and the layer backing store of a hidden panel keeps
    /// another copy of it. Holding them until the next preview would keep that memory resident for
    /// the rest of the session, so they are dropped as soon as the preview ends.
    func releaseContent() {
        model.image = nil
        model.message = nil
        model.appName = nil
        model.windowTitle = nil
        hostingView.layer?.contents = nil
    }

    var onPointerEntered: (() -> Void)?
    var onPointerExited: (() -> Void)?

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

struct WindowPreviewContent: View {
    @ObservedObject var model: WindowPreviewContentModel

    var body: some View {
        VStack(spacing: WindowPreviewGeometry.headerSpacing) {
            VStack(spacing: 2) {
                if let appName = model.appName {
                    Text(appName)
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                }
                if let windowTitle = model.windowTitle, !windowTitle.isEmpty {
                    Text(windowTitle)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(width: model.panelSize.width - 2 * WindowPreviewGeometry.contentPadding, height: WindowPreviewGeometry.headerAreaHeight)
            .clipped()
            Group {
                if let image = model.image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: model.imageSize.width, height: model.imageSize.height)
                        .contentShape(Rectangle())
                        .onTapGesture(perform: model.onActivateWindow)
                        .overlay(alignment: .bottom) {
                            // A still of a window that is not on screen keeps its note next to the
                            // image. The note does not take clicks, so the image still activates the
                            // pinned window.
                            if let message = model.message {
                                Text(message)
                                    .font(.caption)
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: model.imageSize.width - 12)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                    .padding(6)
                                    .allowsHitTesting(false)
                            }
                        }
                } else {
                    VStack(spacing: 8) {
                        Group {
                            if let symbol = SymbolImageCache.image(named: "macwindow", pointSize: 34, weight: .regular) {
                                Image(nsImage: symbol)
                            } else {
                                Image(systemName: "macwindow")
                                    .font(.largeTitle)
                            }
                        }
                            .foregroundStyle(.secondary)
                        Text(model.message ?? DockStrings.text(.previewUnavailable, language: model.language))
                            .font(.body)
                            .foregroundStyle(.secondary)
                        if model.showsSettingsButton {
                            Button(DockStrings.text(.screenRecordingSettings, language: model.language), action: model.onOpenScreenRecordingSettings)
                                .buttonStyle(.borderless)
                        }
                    }
                    .frame(width: model.imageSize.width, height: model.imageSize.height)
                }
            }
            // Keep this region exactly the size computed for the image. Expanding it to all remaining
            // space leaves material-colored bars around portrait or otherwise height-constrained previews.
            .frame(width: model.imageSize.width, height: model.imageSize.height)
        }
        .padding(WindowPreviewGeometry.contentPadding)
        .frame(width: model.panelSize.width, height: model.panelSize.height)
        .animation(.easeInOut(duration: WindowPreviewGeometry.transitionDuration), value: model.panelSize)
        .animation(.easeInOut(duration: WindowPreviewGeometry.transitionDuration), value: model.imageSize)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { inside in
            if inside { model.onPointerEntered() } else { model.onPointerExited() }
        }
    }
}
