import AppKit
let folder = CommandLine.arguments[1]
for pt in [16,32,128,256,512] {
    for s in 1...2 {
        let size = pt*s
        let b = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:b)!
        let scale = CGFloat(size)/1024
        NSGraphicsContext.current!.cgContext.scaleBy(x:scale,y:scale)
        let box = NSBezierPath(roundedRect:NSRect(x:94,y:94,width:836,height:836),xRadius:192,yRadius:192)
        NSGradient(starting:NSColor(red:1,green:0.50,blue:0.34,alpha:1),ending:NSColor(red:0.93,green:0.12,blue:0.32,alpha:1))!.draw(in:box,angle:-80)
        let path = NSBezierPath()
        path.move(to:NSPoint(x:285,y:338))
        path.line(to:NSPoint(x:494,y:724))
        path.curve(to:NSPoint(x:530,y:724),controlPoint1:NSPoint(x:502,y:740),controlPoint2:NSPoint(x:522,y:740))
        path.line(to:NSPoint(x:739,y:338))
        path.lineWidth=109
        path.lineCapStyle = .round
        NSColor.white.setStroke()
        path.stroke()
        let play = NSBezierPath()
        play.move(to:NSPoint(x:481,y:316))
        play.line(to:NSPoint(x:481,y:467))
        play.line(to:NSPoint(x:601,y:391))
        play.close()
        play.lineJoinStyle = .round
        play.lineWidth=20
        NSColor.white.setFill()
        play.fill()
        play.stroke()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(pt)x\(pt)" + (s==2 ? "@2x.png" : ".png")
        try b.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:folder+"/"+name))
    }
}
