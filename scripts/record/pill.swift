import AppKit
import SwiftUI
// usage: pill out.png all,keys pressed,keys
let a = Array(CommandLine.arguments.dropFirst())
let keys = a[1].split(separator: " ").map(String.init), down = Set(a[2].split(separator: " ").map(String.init))
MainActor.assumeIsolated {
  let v = HStack(spacing: 9) {
    ForEach(keys, id: \.self) { k in
      let on = down.contains(k)
      Text(k).font(.system(size: k.count > 1 ? 24 : 31, weight: .semibold, design: .rounded))
        .foregroundColor(.white.opacity(on ? 1 : 0.6))
        .frame(width: 60, height: 56)
        .background(RoundedRectangle(cornerRadius: 14).fill(on
          ? LinearGradient(colors: [Color(red: 0.30, green: 0.62, blue: 1), Color(red: 0.12, green: 0.43, blue: 0.98)], startPoint: .top, endPoint: .bottom)
          : LinearGradient(colors: [.white.opacity(0.17), .white.opacity(0.10)], startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(on ? 0.55 : 0.2), lineWidth: 1))
        .shadow(color: on ? Color(red: 0.1, green: 0.4, blue: 1).opacity(0.55) : .clear, radius: 7)
        .offset(y: on ? 1 : 0)
    }
  }
  .padding(10)
  .background(RoundedRectangle(cornerRadius: 24).fill(Color.white.opacity(0.16)))
  .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.14)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
  .padding(12)
  let r = ImageRenderer(content: v); r.scale = 2
  try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[0]))
}
