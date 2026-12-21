import CoreText
import SwiftUI

enum PomodoroTheme {
    static let ink = Color(white: 0)
    static let slate = Color(red: 61 / 255, green: 59 / 255, blue: 79 / 255)
    static let muted = Color(red: 85 / 255, green: 83 / 255, blue: 104 / 255)
    static let canvas = Color(white: 233 / 255)
    static let surface = Color(white: 238 / 255)
    static let cream = Color(red: 253 / 255, green: 252 / 255, blue: 249 / 255)
    static let line = Color(white: 204 / 255)
    static let dark = Color(white: 42 / 255)
    static let green = Color(red: 40 / 255, green: 233 / 255, blue: 159 / 255)
    static let mint = Color(red: 197 / 255, green: 255 / 255, blue: 214 / 255)
    static let pink = Color(red: 255 / 255, green: 207 / 255, blue: 254 / 255)

    static func registerFonts() {
        for name in ["Anybody-ExtraBold", "Anybody-SemiBold", "SpaceMono-Regular"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    static func display(_ size: CGFloat, heavy: Bool = false) -> Font {
        .custom(heavy ? "Anybody-ExtraBold" : "Anybody-SemiBold", size: size)
    }

    static func mono(_ size: CGFloat = 12) -> Font {
        .custom("SpaceMono-Regular", size: size)
    }
}

struct DottedCanvas: View {
    var body: some View {
        Canvas { context, size in
            var dots = Path()
            for x in stride(from: CGFloat(8), to: size.width, by: 12) {
                for y in stride(from: CGFloat(8), to: size.height, by: 12) {
                    dots.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
            context.fill(dots, with: .color(PomodoroTheme.muted.opacity(0.36)))
        }
        .background(PomodoroTheme.canvas)
        .accessibilityHidden(true)
    }
}

struct FlatButtonStyle: ButtonStyle {
    var fill = PomodoroTheme.surface
    var ink = PomodoroTheme.slate
    var border = PomodoroTheme.line

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(ink)
            .background(fill)
            .overlay { Rectangle().strokeBorder(border, lineWidth: 1).allowsHitTesting(false) }
            .opacity(configuration.isPressed ? 0.74 : 1)
            .contentShape(Rectangle())
    }
}
