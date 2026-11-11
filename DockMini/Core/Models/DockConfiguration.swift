import Foundation

enum DockEdge: String, CaseIterable, Identifiable, Codable, Sendable {
    case left, right, bottom
    var id: String { rawValue }
}

struct DockConfiguration: Codable, Equatable, Sendable {
    static let dockLengthRange = 160.0...720.0
    static let thicknessRange = 48.0...120.0
    static let iconSizeRange = 24.0...80.0
    static let itemSpacingRange = 0.0...24.0
    static let revealStripRange = 2.0...16.0
    static let hideDelayRange = 0.0...2.0
    static let previewPanelWidthRange = 240.0...640.0
    static let previewPanelHeightRange = 180.0...760.0

    var edge: DockEdge
    var dockLength: Double
    var thickness: Double
    var iconSize: Double
    var itemSpacing: Double
    var revealStrip: Double
    var animationDuration: Double
    var hideDelay: Double
    var autoHide: Bool
    var showsWindowTitles: Bool
    var previewMode: WindowPreviewMode
    var previewPanelWidth: Double
    var automaticallySizesPreviewHeight: Bool
    var previewPanelHeight: Double
    var edgePosition: Double
    var language: DockLanguage
    var pinShortcut: PinShortcut

    init(
        edge: DockEdge = .left,
        dockLength: Double = 360,
        thickness: Double = 68,
        iconSize: Double = 42,
        itemSpacing: Double = 8,
        revealStrip: Double = 4,
        animationDuration: Double = 0.20,
        hideDelay: Double = 0.50,
        autoHide: Bool = true,
        showsWindowTitles: Bool = true,
        previewMode: WindowPreviewMode = .pinnedSnapshot,
        previewPanelWidth: Double = 360,
        automaticallySizesPreviewHeight: Bool = true,
        previewPanelHeight: Double = 360,
        edgePosition: Double = 0.5,
        language: DockLanguage = DockLanguageMatcher.systemMatch,
        pinShortcut: PinShortcut = .defaultValue
    ) {
        self.edge = edge
        self.dockLength = Self.dockLengthRange.clamp(dockLength)
        self.thickness = Self.thicknessRange.clamp(thickness)
        self.iconSize = Self.iconSizeRange.clamp(iconSize)
        self.itemSpacing = Self.itemSpacingRange.clamp(itemSpacing)
        self.revealStrip = Self.revealStripRange.clamp(revealStrip)
        self.animationDuration = (0.0...1.0).clamp(animationDuration)
        self.hideDelay = Self.hideDelayRange.clamp(hideDelay)
        self.autoHide = autoHide
        self.showsWindowTitles = showsWindowTitles
        self.previewMode = previewMode
        self.previewPanelWidth = Self.previewPanelWidthRange.clamp(previewPanelWidth)
        self.automaticallySizesPreviewHeight = automaticallySizesPreviewHeight
        self.previewPanelHeight = Self.previewPanelHeightRange.clamp(previewPanelHeight)
        self.edgePosition = (0.0...1.0).clamp(edgePosition)
        self.language = language
        self.pinShortcut = pinShortcut
    }

    func validated() -> Self {
        Self(
            edge: edge,
            dockLength: dockLength,
            thickness: thickness,
            iconSize: iconSize,
            itemSpacing: itemSpacing,
            revealStrip: revealStrip,
            animationDuration: animationDuration,
            hideDelay: hideDelay,
            autoHide: autoHide,
            showsWindowTitles: showsWindowTitles,
            previewMode: previewMode,
            previewPanelWidth: previewPanelWidth,
            automaticallySizesPreviewHeight: automaticallySizesPreviewHeight,
            previewPanelHeight: previewPanelHeight,
            edgePosition: edgePosition,
            language: language,
            pinShortcut: pinShortcut
        )
    }

    private enum CodingKeys: String, CodingKey {
        case edge, dockLength, thickness, iconSize, itemSpacing, revealStrip
        case animationDuration, hideDelay, autoHide, showsWindowTitles, previewMode, edgePosition, language
        case previewPanelWidth, automaticallySizesPreviewHeight, previewPanelHeight, pinShortcut
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            edge: try values.decodeIfPresent(DockEdge.self, forKey: .edge) ?? .left,
            dockLength: try values.decodeIfPresent(Double.self, forKey: .dockLength) ?? 360,
            thickness: try values.decodeIfPresent(Double.self, forKey: .thickness) ?? 68,
            iconSize: try values.decodeIfPresent(Double.self, forKey: .iconSize) ?? 42,
            itemSpacing: try values.decodeIfPresent(Double.self, forKey: .itemSpacing) ?? 8,
            revealStrip: try values.decodeIfPresent(Double.self, forKey: .revealStrip) ?? 4,
            animationDuration: try values.decodeIfPresent(Double.self, forKey: .animationDuration) ?? 0.20,
            hideDelay: try values.decodeIfPresent(Double.self, forKey: .hideDelay) ?? 0.50,
            autoHide: try values.decodeIfPresent(Bool.self, forKey: .autoHide) ?? true,
            showsWindowTitles: try values.decodeIfPresent(Bool.self, forKey: .showsWindowTitles) ?? true,
            previewMode: try values.decodeIfPresent(WindowPreviewMode.self, forKey: .previewMode) ?? .pinnedSnapshot,
            previewPanelWidth: try values.decodeIfPresent(Double.self, forKey: .previewPanelWidth) ?? 360,
            automaticallySizesPreviewHeight: try values.decodeIfPresent(Bool.self, forKey: .automaticallySizesPreviewHeight) ?? true,
            previewPanelHeight: try values.decodeIfPresent(Double.self, forKey: .previewPanelHeight) ?? 360,
            edgePosition: try values.decodeIfPresent(Double.self, forKey: .edgePosition) ?? 0.5,
            language: try values.decodeIfPresent(DockLanguage.self, forKey: .language) ?? DockLanguageMatcher.systemMatch,
            pinShortcut: try values.decodeIfPresent(PinShortcut.self, forKey: .pinShortcut) ?? .defaultValue
        )
    }
}

private extension ClosedRange where Bound == Double {
    func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return lowerBound }
        return Swift.min(Swift.max(value, lowerBound), upperBound)
    }
}
