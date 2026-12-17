import AppKit
import SwiftUI

// Draws the app icon: two windows, the front one lit. Run it from the repo root:
//   swift scripts/gen-icon.swift
// It writes Resources/AppIcon.icns and the README icon.

let icnsPath = "Resources/AppIcon.icns"
let readmePath = "docs/media/icon.png"

func rgb(_ hex: UInt32) -> Color {
    Color(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
}

func vertical(_ top: Color, _ bottom: Color) -> LinearGradient {
    LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
}

func rounded(_ radius: CGFloat) -> RoundedRectangle {
    RoundedRectangle(cornerRadius: radius, style: .continuous)
}

let glow = rgb(0x7A5CFF)

// Drawn on a 100 x 100 tile.
struct IconTile: View {
    // At 16 and 32 px the windows are larger and the rear one is brighter.
    var small = false

    private var window: CGSize { small ? CGSize(width: 54, height: 42) : CGSize(width: 46, height: 36) }
    private var radius: CGFloat { small ? 10 : 9 }
    private var gap: CGFloat { small ? 6 : 4 }
    private var front: CGSize { small ? CGSize(width: 11, height: 12) : CGSize(width: 9, height: 9) }
    private var rear: CGSize { small ? CGSize(width: -12, height: -13) : CGSize(width: -11, height: -10) }

    var body: some View {
        ZStack {
            rounded(22.5).fill(vertical(rgb(0x2C2B3C), rgb(0x0C0B14)))
            rounded(22.5).fill(RadialGradient(
                colors: [glow.opacity(0.6), glow.opacity(0.16), .clear],
                center: UnitPoint(x: 0.56, y: 0.6), startRadius: 0, endRadius: 64
            ))
            rearWindow
            rounded(radius)
                .fill(vertical(.white, rgb(0xB5A8FF)))
                .overlay(rounded(radius).strokeBorder(.white.opacity(0.9), lineWidth: 0.8))
                .frame(width: window.width, height: window.height)
                .compositingGroup()
                .shadow(color: glow, radius: 6)
                .offset(front)
            rounded(22.5).strokeBorder(vertical(.white.opacity(0.42), .white.opacity(0.07)), lineWidth: 0.9)
        }
        .frame(width: 100, height: 100)
        .clipShape(rounded(22.5))
    }

    // Glass, with a gap cut out around the front window.
    private var rearWindow: some View {
        ZStack {
            rounded(radius)
                .fill(vertical(rgb(0x9C97C8).opacity(small ? 0.85 : 0.62), rgb(0x6F69A0).opacity(small ? 0.75 : 0.5)))
                .overlay(rounded(radius).strokeBorder(.white.opacity(0.38), lineWidth: 0.8))
                .frame(width: window.width, height: window.height)
                .offset(rear)
            rounded(radius + gap)
                .frame(width: window.width + gap * 2, height: window.height + gap * 2)
                .offset(front)
                .blendMode(.destinationOut)
        }
        .frame(width: 100, height: 100)
        .compositingGroup()
    }
}

// `tile` is the share of the canvas the icon fills. macOS icons leave a margin:
// 824 of 1024 px.
@MainActor
func png(pixels: CGFloat, tile: CGFloat) -> Data {
    let view = IconTile(small: pixels <= 32)
        .scaleEffect(tile)
        .frame(width: 100, height: 100)
    let renderer = ImageRenderer(content: view)
    renderer.scale = pixels / 100
    let image = renderer.cgImage!
    precondition(image.width == Int(pixels) && image.height == Int(pixels), "wrong size for \(pixels) px")
    return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
}

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }

try MainActor.assumeIsolated {
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
            try png(pixels: CGFloat(points * scale), tile: 824 / 1024).write(to: iconset.appendingPathComponent(name))
        }
    }
    try png(pixels: 256, tile: 1).write(to: URL(fileURLWithPath: readmePath))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", icnsPath]
try iconutil.run()
iconutil.waitUntilExit()
precondition(iconutil.terminationStatus == 0, "iconutil failed")

print("✅ wrote \(icnsPath) and \(readmePath)")
