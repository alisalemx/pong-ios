import SwiftUI

/// Clean, minimal palette: soft cool-gray background, dark slate, a calm indigo accent.
enum Theme {
    static let backgroundTop    = Color(red: 0.957, green: 0.965, blue: 0.984) // #F4F6FB
    static let backgroundBottom = Color(red: 0.906, green: 0.922, blue: 0.953) // #E7EBF3
    static let slate            = Color(red: 0.169, green: 0.176, blue: 0.259) // #2B2D42
    static let accent           = Color(red: 0.357, green: 0.424, blue: 1.000) // #5B6CFF
    static let centerLine       = Color(red: 0.788, green: 0.812, blue: 0.867) // #C9CFDD
    static let mutedText        = Color(red: 0.510, green: 0.541, blue: 0.616) // #828A9D

    static let background = LinearGradient(
        colors: [backgroundTop, backgroundBottom],
        startPoint: .top,
        endPoint: .bottom
    )
}

extension Font {
    /// Friendly rounded system font, used throughout for the minimal look.
    static func rounded(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}
