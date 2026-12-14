import Foundation
import SwiftUI

/// Daymark brand identity: "Time, made friendly."
///
/// Colours come from the app icon (ip-as-logo A1, hourglass buddy):
/// a deep indigo body, warm amber accents, on muted periwinkle.
/// The app itself uses native SF Pro and system materials; this palette
/// is reserved for brand moments (icon, onboarding, widget defaults).
enum Brand {
    /// Deep navy: primary brand colour (hourglass body), sampled from the final icon artwork.
    static let indigo = Color(red: 0.118, green: 0.149, blue: 0.259) // #1E2642
    /// Warm amber: secondary brand colour (sand, caps, highlights).
    static let amber = Color(red: 0.890, green: 0.592, blue: 0.235) // #E3973C
    /// Dusty periwinkle: icon background.
    static let periwinkle = Color(red: 0.498, green: 0.565, blue: 0.659) // #7F90A8

    static let gradient = LinearGradient(
        colors: [indigo, Color(red: 0.35, green: 0.38, blue: 0.85)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Liquid Glass card treatment (macOS 26+), with a frosted-material
/// fallback on earlier systems. Never stack glass on glass.
struct GlassCardModifier: ViewModifier {
    var tint: Color? = nil
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            if let tint {
                content
                    .glassEffect(.regular.tint(tint.opacity(0.18)).interactive(), in: .rect(cornerRadius: cornerRadius))
            } else {
                content
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(.white.opacity(0.25), lineWidth: 1)
                }
        }
    }
}

extension View {
    func glassCard(tint: Color? = nil, cornerRadius: CGFloat = 16) -> some View {
        modifier(GlassCardModifier(tint: tint, cornerRadius: cornerRadius))
    }
}
