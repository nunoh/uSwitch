import AppKit
import SwiftUI

// usage: art OUT_DIR
// Draws a picture for Preview, for when the photo can't be downloaded.

struct Hills: Shape {
    let phase: CGFloat
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 0, y: r.maxY))
            for x in stride(from: CGFloat(0), through: r.width, by: 2) {
                let t = x / r.width * .pi * 3 + phase
                p.addLine(to: CGPoint(x: x, y: r.height * (0.45 + 0.28 * sin(t) + 0.12 * sin(t * 2.3))))
            }
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        }
    }
}

func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

func scene(sky: [Color], sun: Color, sunAt: CGSize, far: Color, near: Color) -> some View {
    ZStack(alignment: .bottom) {
        LinearGradient(colors: sky, startPoint: .top, endPoint: .bottom)
        Circle().fill(sun).frame(width: 130).offset(sunAt)
        Hills(phase: 0.4).fill(far).frame(height: 240)
        Hills(phase: 2.1).fill(near).frame(height: 140)
    }
    .frame(width: 900, height: 600)
}

let dir = CommandLine.arguments[1]

MainActor.assumeIsolated {
    let pictures: [(String, AnyView)] = [
        ("Sunset.png", AnyView(scene(
            sky: [rgb(1, 0.7, 0.42), rgb(0.95, 0.45, 0.5), rgb(0.42, 0.36, 0.62)],
            sun: rgb(1, 0.91, 0.72), sunAt: CGSize(width: 190, height: -250),
            far: rgb(0.34, 0.25, 0.5), near: rgb(0.2, 0.15, 0.35)))),
    ]
    for (name, view) in pictures {
        let r = ImageRenderer(content: view)
        r.scale = 2
        let png = NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
        try! png.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name))
    }
}
