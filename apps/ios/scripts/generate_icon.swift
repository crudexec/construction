// Original BuildFlo asset-cube mark. No external image assets.
import Foundation
import CoreGraphics
import ImageIO
let size = CommandLine.arguments.count > 2 ? Int(CommandLine.arguments[2])! : 1024
let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
context.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
context.setFillColor(CGColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
context.setStrokeColor(CGColor(gray: 1, alpha: 1)); context.setLineWidth(42); context.setLineJoin(.round); context.setLineCap(.round)
context.move(to: CGPoint(x: 512, y: 790)); context.addLine(to: CGPoint(x: 760, y: 650)); context.addLine(to: CGPoint(x: 760, y: 375)); context.addLine(to: CGPoint(x: 512, y: 235)); context.addLine(to: CGPoint(x: 264, y: 375)); context.addLine(to: CGPoint(x: 264, y: 650)); context.closePath()
context.move(to: CGPoint(x: 264, y: 650)); context.addLine(to: CGPoint(x: 512, y: 510)); context.addLine(to: CGPoint(x: 760, y: 650)); context.move(to: CGPoint(x: 512, y: 510)); context.addLine(to: CGPoint(x: 512, y: 235)); context.strokePath()
let image = context.makeImage()!
let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(destination, image, nil)
if !CGImageDestinationFinalize(destination) { fatalError("Could not write app icon") }
