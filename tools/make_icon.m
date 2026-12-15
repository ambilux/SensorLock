#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>

static void drawIcon(CGContextRef ctx, CGFloat size) {
    CGFloat s = size / 1024.0;
    CGContextSaveGState(ctx);
    CGContextScaleCTM(ctx, s, s);

    // Clear background
    CGContextClearRect(ctx, CGRectMake(0, 0, 1024, 1024));

    // Standard macOS icon canvas bounds (824x824 centered in 1024x1024)
    CGRect box = CGRectMake(100, 100, 824, 824);
    CGFloat radius = 185.0;
    NSBezierPath *squircle = [NSBezierPath bezierPathWithRoundedRect:box xRadius:radius yRadius:radius];

    // Subtle drop shadow
    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, -18), 36,
                                [[NSColor colorWithWhite:0.0 alpha:0.38] CGColor]);
    [[NSColor colorWithRed:0.10 green:0.12 blue:0.15 alpha:1.0] setFill];
    [squircle fill];
    CGContextRestoreGState(ctx);

    // Clip to squircle for interior artwork
    CGContextSaveGState(ctx);
    [squircle addClip];

    // Deep graphite-slate background gradient
    NSGradient *bgGrad = [[NSGradient alloc]
        initWithStartingColor:[NSColor colorWithRed:0.20 green:0.23 blue:0.28 alpha:1.0]
                  endingColor:[NSColor colorWithRed:0.08 green:0.09 blue:0.12 alpha:1.0]];
    [bgGrad drawInRect:box angle:-90.0];

    // Subtle top ambient sheen
    NSGradient *sheen = [[NSGradient alloc]
        initWithStartingColor:[NSColor colorWithRed:0.55 green:0.68 blue:0.95 alpha:0.14]
                  endingColor:[NSColor colorWithRed:0.55 green:0.68 blue:0.95 alpha:0.0]];
    [sheen drawFromCenter:CGPointMake(512, 860) radius:0
                 toCenter:CGPointMake(512, 860) radius:520
                  options:NSGradientDrawsBeforeStartingLocation];

    // Subtle concentric motion/vibration rings (calm, understated)
    CGPoint center = CGPointMake(512, 470);
    CGFloat ringRadii[] = {235, 305, 375};
    CGFloat ringAlphas[] = {0.20, 0.12, 0.06};
    for (int i = 0; i < 3; i++) {
        NSBezierPath *ring = [NSBezierPath bezierPath];
        [ring appendBezierPathWithArcWithCenter:center
                                         radius:ringRadii[i]
                                     startAngle:-38
                                       endAngle:38
                                      clockwise:NO];
        ring.lineWidth = 14.0;
        ring.lineCapStyle = NSLineCapStyleRound;
        [[NSColor colorWithRed:0.62 green:0.78 blue:1.0 alpha:ringAlphas[i]] setStroke];
        [ring stroke];

        NSBezierPath *ringLeft = [NSBezierPath bezierPath];
        [ringLeft appendBezierPathWithArcWithCenter:center
                                             radius:ringRadii[i]
                                         startAngle:142
                                           endAngle:218
                                          clockwise:NO];
        ringLeft.lineWidth = 14.0;
        ringLeft.lineCapStyle = NSLineCapStyleRound;
        [[NSColor colorWithRed:0.62 green:0.78 blue:1.0 alpha:ringAlphas[i]] setStroke];
        [ringLeft stroke];
    }

    // Padlock shackle
    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, -10), 22,
                                [[NSColor colorWithWhite:0.0 alpha:0.45] CGColor]);

    NSBezierPath *shackle = [NSBezierPath bezierPath];
    CGFloat shackleRadius = 86.0;
    CGFloat shackleTopY = 595.0;
    [shackle moveToPoint:CGPointMake(512 - shackleRadius, 480)];
    [shackle lineToPoint:CGPointMake(512 - shackleRadius, shackleTopY)];
    [shackle appendBezierPathWithArcWithCenter:CGPointMake(512, shackleTopY)
                                        radius:shackleRadius
                                    startAngle:180
                                      endAngle:0
                                     clockwise:YES];
    [shackle lineToPoint:CGPointMake(512 + shackleRadius, 480)];
    shackle.lineWidth = 42.0;
    shackle.lineCapStyle = NSLineCapStyleRound;
    [[NSColor colorWithRed:0.86 green:0.89 blue:0.93 alpha:1.0] setStroke];
    [shackle stroke];

    // Padlock body
    CGRect lockBody = CGRectMake(354, 286, 316, 246);
    NSBezierPath *bodyPath = [NSBezierPath bezierPathWithRoundedRect:lockBody xRadius:56 yRadius:56];
    [[NSColor colorWithRed:0.94 green:0.96 blue:0.98 alpha:1.0] setFill];
    [bodyPath fill];
    CGContextRestoreGState(ctx);

    // Sculpted silver gradient on lock body
    CGContextSaveGState(ctx);
    [bodyPath addClip];
    NSGradient *lockGrad = [[NSGradient alloc]
        initWithStartingColor:[NSColor colorWithRed:0.98 green:0.99 blue:1.0 alpha:1.0]
                  endingColor:[NSColor colorWithRed:0.79 green:0.83 blue:0.88 alpha:1.0]];
    [lockGrad drawInRect:lockBody angle:-90.0];
    CGContextRestoreGState(ctx);

    // Subtle keyhole
    NSColor *keyColor = [NSColor colorWithRed:0.14 green:0.17 blue:0.22 alpha:1.0];
    [keyColor setFill];
    NSBezierPath *holeTop = [NSBezierPath bezierPathWithOvalInRect:CGRectMake(484, 404, 56, 56)];
    [holeTop fill];
    NSBezierPath *holeStem = [NSBezierPath bezierPathWithRoundedRect:CGRectMake(498, 344, 28, 72) xRadius:12 yRadius:12];
    [holeStem fill];

    // Delicate inner border rim for Apple-like glass finish
    NSBezierPath *rim = [NSBezierPath bezierPathWithRoundedRect:CGRectInset(box, 2, 2) xRadius:radius - 2 yRadius:radius - 2];
    rim.lineWidth = 4.0;
    [[NSColor colorWithWhite:1.0 alpha:0.12] setStroke];
    [rim stroke];

    CGContextRestoreGState(ctx); // end squircle clip
    CGContextRestoreGState(ctx);
}

static NSData *renderPNGData(int px) {
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc]
        initWithBitmapDataPlanes:NULL
                      pixelsWide:px
                      pixelsHigh:px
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
    drawIcon(gctx.CGContext, (CGFloat)px);
    [NSGraphicsContext restoreGraphicsState];

    return [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}

static void appendBE32(NSMutableData *data, uint32_t val) {
    uint32_t be = CFSwapInt32HostToBig(val);
    [data appendBytes:&be length:4];
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 2) {
            fprintf(stderr, "Usage: make_icon <output.icns> [preview.png]\n");
            return 1;
        }
        NSString *outPath = [NSString stringWithUTF8String:argv[1]];
        NSString *previewPath = argc > 2 ? [NSString stringWithUTF8String:argv[2]] : nil;

        struct { const char tag[4]; int px; } entries[] = {
            {"icp4", 16},
            {"icp5", 32},
            {"ic11", 32},
            {"icp6", 64},
            {"ic12", 64},
            {"ic07", 128},
            {"ic13", 256},
            {"ic08", 256},
            {"ic14", 512},
            {"ic09", 512},
            {"ic10", 1024},
        };

        NSMutableData *body = [NSMutableData data];
        for (size_t i = 0; i < sizeof(entries) / sizeof(entries[0]); i++) {
            NSData *png = renderPNGData(entries[i].px);
            if (!png) return 1;
            if (previewPath && entries[i].px == 512 && memcmp(entries[i].tag, "ic09", 4) == 0) {
                [png writeToFile:previewPath atomically:YES];
            }
            [body appendBytes:entries[i].tag length:4];
            appendBE32(body, (uint32_t)(8 + png.length));
            [body appendData:png];
        }

        NSMutableData *icns = [NSMutableData dataWithCapacity:8 + body.length];
        [icns appendBytes:"icns" length:4];
        appendBE32(icns, (uint32_t)(8 + body.length));
        [icns appendData:body];

        if (![icns writeToFile:outPath atomically:YES]) {
            fprintf(stderr, "Failed writing %s\n", outPath.UTF8String);
            return 1;
        }
    }
    return 0;
}
