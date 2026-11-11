import CoreGraphics

enum DockItemLayout {
    static let edgePadding: CGFloat = 10

    static func size(for configuration: DockConfiguration) -> CGSize {
        CGSize(
            width: configuration.edge == .bottom ? 84 : max(configuration.thickness - 20, 28),
            height: min(configuration.iconSize, max(configuration.thickness - 20, 20)) + 18
        )
    }

    static func stride(for configuration: DockConfiguration) -> CGFloat {
        length(of: size(for: configuration), for: configuration) + configuration.itemSpacing
    }

    /// Length along the dock's axis needed to show every item with edge padding on both ends.
    static func requiredLength(itemCount: Int, for configuration: DockConfiguration) -> CGFloat {
        guard itemCount > 0 else { return 2 * edgePadding }
        let itemLength = length(of: size(for: configuration), for: configuration)
        return 2 * edgePadding
            + CGFloat(itemCount) * itemLength
            + CGFloat(itemCount - 1) * configuration.itemSpacing
    }

    private static func length(of size: CGSize, for configuration: DockConfiguration) -> CGFloat {
        configuration.edge == .bottom ? size.width : size.height
    }
}
