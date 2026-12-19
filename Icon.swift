import AppKit
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let n = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:n, pixelsHigh:n, bitsPerSample:8, samplesPerPixel:4, hasAlpha:true, isPlanar:false, colorSpaceName:.deviceRGB, bytesPerRow:0, bitsPerPixel:0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        let factor = CGFloat(n)/100
        NSGraphicsContext.current!.cgContext.scaleBy(x:factor,y:factor)
        let path = NSBezierPath(roundedRect:NSRect(x:9,y:9,width:82,height:82),xRadius:19,yRadius:19)
        NSColor.black.setFill(); path.fill()
        for y: CGFloat in [65,49,33] {
            let line = NSBezierPath()
            line.move(to:.init(x:47,y:y))
            line.line(to:.init(x:y == 33 ? 63 : 73,y:y))
            line.lineWidth = 5
            line.lineCapStyle = .round
            NSColor.white.setStroke()
            line.stroke()
            let check = NSBezierPath()
            check.move(to:.init(x:25,y:y))
            check.line(to:.init(x:29,y:y-4))
            check.line(to:.init(x:37,y:y+5))
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            check.lineWidth = 4
            NSColor.white.setStroke()
            check.stroke()
        }
        NSGraphicsContext.current = nil
        let suffix = scale == 2 ? "@2x" : ""
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/WorkTracker.iconset/icon_\(size)x\(size)\(suffix).png"))
    }
}
