import AppKit
import SwiftUI

/// Hover title capsule: sized to its text up to a maximum width; longer titles scroll continuously like a marquee.
/// Motion is computed per frame from the clock, not from SwiftUI animations, which the panel's root suppresses.
struct TitleCapsule: View {
    @Environment(\.colorScheme) private var colorScheme

    let text: String
    let maximumWidth: CGFloat
    var verticalPadding: CGFloat = 2
    /// Marquee scrolling for overflowing text; when false the title stays static and truncated.
    var scrolls: Bool = false

    private static let horizontalPadding: CGFloat = 6
    private static let font = NSFont.preferredFont(forTextStyle: .caption2)

    private var textWidth: CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: Self.font]).width)
    }

    private var capsuleBackground: Color {
        colorScheme == .dark ? .white.opacity(0.82) : .black.opacity(0.68)
    }

    private var capsuleForeground: Color {
        colorScheme == .dark ? .black : .white
    }

    private var label: some View {
        Text(text)
            .font(.caption2)
            .lineLimit(1)
            .fixedSize()
    }

    var body: some View {
        let contentWidth = max(1, maximumWidth - 2 * Self.horizontalPadding)
        Group {
            if scrolls, textWidth > contentWidth {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    HStack(spacing: TitleMarquee.gap) {
                        label
                        label
                    }
                    .offset(x: -TitleMarquee.travel(
                        elapsed: context.date.timeIntervalSinceReferenceDate,
                        textWidth: textWidth
                    ))
                    .frame(width: contentWidth, alignment: .leading)
                    .clipped()
                }
            } else {
                Text(text)
                    .font(.caption2)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(width: min(textWidth, contentWidth), alignment: .leading)
            }
        }
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.vertical, verticalPadding)
        .foregroundStyle(capsuleForeground)
        .background(capsuleBackground, in: Capsule())
    }
}
