import AppKit
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        NSGraphicsContext.current!.cgContext.scaleBy(x:CGFloat(pixels)/1024,y:CGFloat(pixels)/1024)
        func key(_ y: CGFloat,_ height: CGFloat) -> NSBezierPath {
            NSBezierPath(roundedRect:NSRect(x:100,y:y,width:824,height:height),xRadius:185,yRadius:185)
        }
        NSColor(calibratedRed:0.045,green:0.108,blue:0.23,alpha:1).setFill()
        key(86,824).fill()
        NSGradient(starting:NSColor(calibratedRed:0.08,green:0.24,blue:0.54,alpha:1),
                   ending:NSColor(calibratedRed:0.2,green:0.54,blue:0.98,alpha:1))!.draw(in:key(154,784),angle:90)
        let control = NSBezierPath()
        control.move(to:NSPoint(x:310,y:439))
        control.line(to:NSPoint(x:512,y:641))
        control.line(to:NSPoint(x:714,y:439))
        control.lineCapStyle = .round
        control.lineJoinStyle = .round
        control.lineWidth = pixels <= 32 ? 102 : 90
        NSColor.white.setStroke()
        control.stroke()
        NSGraphicsContext.restoreGraphicsState()
        let file = "build/Cmdless.iconset/icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
    }
}
