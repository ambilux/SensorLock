#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>

static void drawMiniIcon(CGContextRef ctx, CGRect rect) {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx, rect.origin.x, rect.origin.y);
    CGFloat s = rect.size.width / 1024.0;
    CGContextScaleCTM(ctx, s, s);

    CGRect box = CGRectMake(100, 100, 824, 824);
    CGFloat radius = 185.0;
    NSBezierPath *squircle = [NSBezierPath bezierPathWithRoundedRect:box xRadius:radius yRadius:radius];

    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, -18), 36,
                                [[NSColor colorWithWhite:0.0 alpha:0.55] CGColor]);
    [[NSColor colorWithRed:0.10 green:0.12 blue:0.15 alpha:1.0] setFill];
    [squircle fill];
    CGContextRestoreGState(ctx);

    CGContextSaveGState(ctx);
    [squircle addClip];

    NSGradient *bgGrad = [[NSGradient alloc]
        initWithStartingColor:[NSColor colorWithRed:0.22 green:0.25 blue:0.31 alpha:1.0]
                  endingColor:[NSColor colorWithRed:0.08 green:0.09 blue:0.12 alpha:1.0]];
    [bgGrad drawInRect:box angle:-90.0];

    NSGradient *sheen = [[NSGradient alloc]
        initWithStartingColor:[NSColor colorWithRed:0.55 green:0.68 blue:0.95 alpha:0.15]
                  endingColor:[NSColor colorWithRed:0.55 green:0.68 blue:0.95 alpha:0.0]];
    [sheen drawFromCenter:CGPointMake(512, 860) radius:0
                 toCenter:CGPointMake(512, 860) radius:520
                  options:NSGradientDrawsBeforeStartingLocation];

    CGPoint center = CGPointMake(512, 470);
    CGFloat ringRadii[] = {235, 305, 375};
    CGFloat ringAlphas[] = {0.22, 0.13, 0.07};
    for (int i = 0; i < 3; i++) {
        NSBezierPath *ring = [NSBezierPath bezierPath];
        [ring appendBezierPathWithArcWithCenter:center radius:ringRadii[i] startAngle:-38 endAngle:38 clockwise:NO];
        ring.lineWidth = 14.0;
        ring.lineCapStyle = NSLineCapStyleRound;
        [[NSColor colorWithRed:0.62 green:0.78 blue:1.0 alpha:ringAlphas[i]] setStroke];
        [ring stroke];

        NSBezierPath *ringLeft = [NSBezierPath bezierPath];
        [ringLeft appendBezierPathWithArcWithCenter:center radius:ringRadii[i] startAngle:142 endAngle:218 clockwise:NO];
        ringLeft.lineWidth = 14.0;
        ringLeft.lineCapStyle = NSLineCapStyleRound;
        [[NSColor colorWithRed:0.62 green:0.78 blue:1.0 alpha:ringAlphas[i]] setStroke];
        [ringLeft stroke];
    }

    NSBezierPath *shackle = [NSBezierPath bezierPath];
    CGFloat sr = 86.0, sy = 595.0;
    [shackle moveToPoint:CGPointMake(512 - sr, 480)];
    [shackle lineToPoint:CGPointMake(512 - sr, sy)];
    [shackle appendBezierPathWithArcWithCenter:CGPointMake(512, sy) radius:sr startAngle:180 endAngle:0 clockwise:YES];
    [shackle lineToPoint:CGPointMake(512 + sr, 480)];
    shackle.lineWidth = 42.0;
    shackle.lineCapStyle = NSLineCapStyleRound;
    [[NSColor colorWithRed:0.86 green:0.89 blue:0.93 alpha:1.0] setStroke];
    [shackle stroke];

    CGRect lockBody = CGRectMake(354, 286, 316, 246);
    NSBezierPath *bodyPath = [NSBezierPath bezierPathWithRoundedRect:lockBody xRadius:56 yRadius:56];
    CGContextSaveGState(ctx);
    [bodyPath addClip];
    NSGradient *lockGrad = [[NSGradient alloc]
        initWithStartingColor:[NSColor colorWithRed:0.98 green:0.99 blue:1.0 alpha:1.0]
                  endingColor:[NSColor colorWithRed:0.79 green:0.83 blue:0.88 alpha:1.0]];
    [lockGrad drawInRect:lockBody angle:-90.0];
    CGContextRestoreGState(ctx);

    [[NSColor colorWithRed:0.14 green:0.17 blue:0.22 alpha:1.0] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:CGRectMake(484, 404, 56, 56)] fill];
    [[NSBezierPath bezierPathWithRoundedRect:CGRectMake(498, 344, 28, 72) xRadius:12 yRadius:12] fill];

    NSBezierPath *rim = [NSBezierPath bezierPathWithRoundedRect:CGRectInset(box, 2, 2) xRadius:radius - 2 yRadius:radius - 2];
    rim.lineWidth = 4.0;
    [[NSColor colorWithWhite:1.0 alpha:0.14] setStroke];
    [rim stroke];

    CGContextRestoreGState(ctx);
    CGContextRestoreGState(ctx);
}

static void drawPill(NSString *text, CGFloat x, CGFloat y, CGFloat *outWidth) {
    NSDictionary *attrs = @{
        NSFontAttributeName: [NSFont systemFontOfSize:17 weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: [NSColor colorWithRed:0.80 green:0.85 blue:0.92 alpha:1.0],
    };
    NSSize textSize = [text sizeWithAttributes:attrs];
    CGFloat padX = 18.0;
    CGFloat h = 36.0;
    CGFloat w = textSize.width + padX * 2.0;

    CGRect pillRect = CGRectMake(x, y, w, h);
    NSBezierPath *pill = [NSBezierPath bezierPathWithRoundedRect:pillRect xRadius:h / 2.0 yRadius:h / 2.0];
    [[NSColor colorWithWhite:1.0 alpha:0.06] setFill];
    [pill fill];
    [[NSColor colorWithWhite:1.0 alpha:0.14] setStroke];
    pill.lineWidth = 1.0;
    [pill stroke];

    [text drawAtPoint:CGPointMake(x + padX, y + (h - textSize.height) / 2.0 - 1.0) withAttributes:attrs];
    if (outWidth) *outWidth = w;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 2) return 1;
        NSString *outPath = [NSString stringWithUTF8String:argv[1]];
        int W = 1280, H = 640;

        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc]
            initWithBitmapDataPlanes:NULL
                          pixelsWide:W
                          pixelsHigh:H
                       bitsPerSample:8
                     samplesPerPixel:4
                            hasAlpha:YES
                            isPlanar:NO
                      colorSpaceName:NSCalibratedRGBColorSpace
                         bytesPerRow:0
                        bitsPerPixel:0];

        NSGraphicsContext *gctx = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
        [NSGraphicsContext saveGraphicsState];
        [NSGraphicsContext setCurrentContext:gctx];
        CGContextRef ctx = gctx.CGContext;

        // Calm deep Apple-like dark background
        NSGradient *bg = [[NSGradient alloc]
            initWithStartingColor:[NSColor colorWithRed:0.09 green:0.11 blue:0.14 alpha:1.0]
                      endingColor:[NSColor colorWithRed:0.05 green:0.06 blue:0.08 alpha:1.0]];
        [bg drawInRect:CGRectMake(0, 0, W, H) angle:-90.0];

        // Subtle ambient glow behind icon
        NSGradient *glow = [[NSGradient alloc]
            initWithStartingColor:[NSColor colorWithRed:0.35 green:0.55 blue:0.95 alpha:0.16]
                      endingColor:[NSColor colorWithRed:0.35 green:0.55 blue:0.95 alpha:0.0]];
        [glow drawFromCenter:CGPointMake(270, 320) radius:0
                    toCenter:CGPointMake(270, 320) radius:320
                     options:NSGradientDrawsBeforeStartingLocation];

        // Subtle decorative background sensor waveform on the far right (flatlining into silence)
        NSBezierPath *wave = [NSBezierPath bezierPath];
        [wave moveToPoint:CGPointMake(0, 88)];
        for (int x = 0; x <= W; x += 6) {
            double norm = (double)x / (double)W;
            double amp = norm < 0.35 ? sin(x * 0.05) * 18.0 * (1.0 - norm / 0.35) : 0.0;
            [wave lineToPoint:CGPointMake(x, 88.0 + amp)];
        }
        wave.lineWidth = 1.5;
        [[NSColor colorWithRed:0.55 green:0.72 blue:1.0 alpha:0.12] setStroke];
        [wave stroke];

        // App icon on the left
        drawMiniIcon(ctx, CGRectMake(120, 170, 300, 300));

        // Title
        CGFloat textX = 468.0;
        NSDictionary *titleAttrs = @{
            NSFontAttributeName: [NSFont systemFontOfSize:68 weight:NSFontWeightSemibold],
            NSForegroundColorAttributeName: [NSColor colorWithRed:0.96 green:0.97 blue:0.99 alpha:1.0],
        };
        [@"SensorLock" drawAtPoint:CGPointMake(textX, 355) withAttributes:titleAttrs];

        // Subtitle
        NSDictionary *subAttrs = @{
            NSFontAttributeName: [NSFont systemFontOfSize:24 weight:NSFontWeightRegular],
            NSForegroundColorAttributeName: [NSColor colorWithRed:0.68 green:0.73 blue:0.81 alpha:1.0],
        };
        [@"Block unauthorized accelerometer & gyroscope access\non Apple Silicon MacBooks."
            drawInRect:CGRectMake(textX, 245, 720, 90)
        withAttributes:subAttrs];

        // Feature pills
        CGFloat px = textX;
        CGFloat pw = 0;
        drawPill(@"No Root", px, 195, &pw); px += pw + 12;
        drawPill(@"SIP Intact", px, 195, &pw); px += pw + 12;
        drawPill(@"Apple Silicon", px, 195, &pw); px += pw + 12;
        drawPill(@"Native macOS", px, 195, &pw);

        [NSGraphicsContext restoreGraphicsState];

        NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        if (![png writeToFile:outPath atomically:YES]) return 1;
    }
    return 0;
}
