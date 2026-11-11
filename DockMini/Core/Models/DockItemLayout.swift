import CoreGraphics

enum DockItemLayout {
    static let edgePadding: CGFloat = 10
    /// Height of the hover title capsule. On a vertical dock it hangs below the last icon, so the panel reserves it.
    static let titleBandHeight: CGFloat = 16

    /// Extra space at the end of a vertical dock, below the last item, that holds its hover title.
    static func trailingTitleBand(for configuration: DockConfiguration) -> CGFloat {
        configuration.edge == .bottom ? 0 : titleBandHeight
    }
    /// Space above the icon that keeps the hover close badge inside the item frame.
    static let badgeInset: CGFloat = 8
    /// Extra hit width beyond the icon, so the icon is easy to hit without claiming the whole cell.
    static let hitPadding: CGFloat = 8

    static func iconSide(for configuration: DockConfiguration) -> CGFloat {
        min(configuration.iconSize, max(configuration.thickness - 20, 20))
    }

    static func size(for configuration: DockConfiguration) -> CGSize {
        CGSize(
            width: configuration.edge == .bottom ? 84 : iconSide(for: configuration) + 2 * badgeInset,
            height: iconSide(for: configuration) + 2 * badgeInset
        )
    }

    /// Item extent across the dock's thickness axis.
    static func crossExtent(for configuration: DockConfiguration) -> CGFloat {
        let size = size(for: configuration)
        return configuration.edge == .bottom ? size.height : size.width
    }

    /// Thickness-axis band that stays free of items, so resizing never overlaps an icon's hit area.
    static func resizeInset(for configuration: DockConfiguration) -> CGFloat {
        max(1, (configuration.thickness - crossExtent(for: configuration)) / 2)
    }

    /// Hover title capsules are capped at 1.5x the icon so they stay inside the panel and can scroll visibly.
    static func titleMaximumWidth(for configuration: DockConfiguration) -> CGFloat {
        iconSide(for: configuration) * 1.5
    }

    static func stride(for configuration: DockConfiguration) -> CGFloat {
        length(of: size(for: configuration), for: configuration) + configuration.itemSpacing
    }

    /// Length along the dock's axis needed to show every item with edge padding on both ends.
    static func requiredLength(itemCount: Int, for configuration: DockConfiguration) -> CGFloat {
        let titleBand = trailingTitleBand(for: configuration)
        guard itemCount > 0 else { return 2 * edgePadding + titleBand }
        let itemLength = length(of: size(for: configuration), for: configuration)
        return 2 * edgePadding + titleBand
            + CGFloat(itemCount) * itemLength
            + CGFloat(itemCount - 1) * configuration.itemSpacing
    }

    /// Hit region of an item: the icon column across the item's full length.
    static func hitFrame(forItemFrame frame: CGRect, configuration: DockConfiguration) -> CGRect {
        let width = min(frame.width, iconSide(for: configuration) + 2 * hitPadding)
        return CGRect(x: frame.midX - width / 2, y: frame.minY, width: width, height: frame.height)
    }

    private static func length(of size: CGSize, for configuration: DockConfiguration) -> CGFloat {
        configuration.edge == .bottom ? size.width : size.height
    }
}
