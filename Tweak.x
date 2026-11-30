// iOS26Battery - iOS 26 style battery icon for the status bar (SpringBoard)
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// YES = percentage inside the icon, NO = icon only
static BOOL kShowPercentInside = YES;

static double numForKey(id obj, NSString *key, double def) {
    if (![obj respondsToSelector:NSSelectorFromString(key)]) return def;
    @try {
        id v = [obj valueForKey:key];
        if ([v respondsToSelector:@selector(doubleValue)]) return [v doubleValue];
    } @catch (__unused NSException *e) {}
    return def;
}

static UIColor *contrastColor(UIColor *c) {
    CGFloat r = 1, g = 1, b = 1, a = 1;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) {
        CGFloat w = 1;
        if ([c getWhite:&w alpha:&a]) { r = g = b = w; }
    }
    CGFloat lum = 0.299 * r + 0.587 * g + 0.114 * b;
    return lum > 0.6 ? UIColor.blackColor : UIColor.whiteColor;
}

@interface I26BatteryView : UIView
@property (nonatomic) double percent;
@property (nonatomic) BOOL charging;
@property (nonatomic) BOOL lowPower;
@property (nonatomic, strong) UIColor *baseColor;
@end

@implementation I26BatteryView {
    CAShapeLayer *_body, *_fill, *_nub, *_bolt;
    UILabel *_inLabel, *_outLabel;
    CALayer *_inMask, *_outMask;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO;
        self.backgroundColor = UIColor.clearColor;
        _baseColor = UIColor.whiteColor;
        _percent = 1.0;

        _body = [CAShapeLayer layer];
        _fill = [CAShapeLayer layer];
        _nub  = [CAShapeLayer layer];
        _bolt = [CAShapeLayer layer];
        [self.layer addSublayer:_body];
        [self.layer addSublayer:_nub];
        [self.layer addSublayer:_fill];

        _outLabel = [UILabel new];
        _inLabel  = [UILabel new];
        for (UILabel *l in @[_outLabel, _inLabel]) {
            l.textAlignment = NSTextAlignmentCenter;
            l.adjustsFontSizeToFitWidth = YES;
            l.minimumScaleFactor = 0.6;
            l.baselineAdjustment = UIBaselineAdjustmentAlignCenters;
            [self addSubview:l];
        }
        _inMask = [CALayer layer];  _inMask.backgroundColor = UIColor.blackColor.CGColor;
        _outMask = [CALayer layer]; _outMask.backgroundColor = UIColor.blackColor.CGColor;
        _inLabel.layer.mask = _inMask;
        _outLabel.layer.mask = _outMask;

        [self.layer addSublayer:_bolt];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self update];
}

- (void)update {
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    if (w < 4 || h < 4) return;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    double p = self.percent;
    if (p > 1.0) p /= 100.0;
    p = MAX(0, MIN(1, p));

    UIColor *base = self.baseColor ?: UIColor.whiteColor;
    UIColor *tint = base;
    if (self.charging)       tint = [UIColor colorWithRed:0.20 green:0.78 blue:0.35 alpha:1];
    else if (self.lowPower)  tint = [UIColor colorWithRed:1.00 green:0.80 blue:0.00 alpha:1];
    else if (p <= 0.20)      tint = [UIColor colorWithRed:1.00 green:0.23 blue:0.19 alpha:1];

    BOOL pct = kShowPercentInside;
    CGFloat nubW = h * 0.17, nubGap = h * 0.06;
    CGFloat bodyW = w - nubW - nubGap;
    CGRect bodyRect = CGRectMake(0, 0, bodyW, h);
    CGFloat radius = h * 0.30;
    CGRect fillRect;
    CGFloat fillRadius;

    if (pct) {
        // Solid capsule: dim body, bright fill flush with the body
        _body.path = [UIBezierPath bezierPathWithRoundedRect:bodyRect cornerRadius:radius].CGPath;
        _body.fillColor = [base colorWithAlphaComponent:0.35].CGColor;
        _body.strokeColor = nil;
        _body.lineWidth = 0;
        CGFloat fw = bodyW * p;
        if (p > 0) fw = MAX(fw, h * 0.6);
        fillRect = CGRectMake(0, 0, fw, h);
        fillRadius = radius;
    } else {
        // Outline + gap + rounded fill (iOS 26 "percentage off")
        CGFloat stroke = h * 0.10, gap = h * 0.06;
        _body.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(bodyRect, stroke / 2, stroke / 2)
                                                cornerRadius:radius - stroke / 2].CGPath;
        _body.fillColor = UIColor.clearColor.CGColor;
        _body.strokeColor = [base colorWithAlphaComponent:0.45].CGColor;
        _body.lineWidth = stroke;
        CGRect inner = CGRectInset(bodyRect, stroke + gap, stroke + gap);
        CGFloat fw = inner.size.width * p;
        if (p > 0) fw = MAX(fw, inner.size.height * 0.6);
        fillRect = CGRectMake(inner.origin.x, inner.origin.y, fw, inner.size.height);
        fillRadius = inner.size.height * 0.36;
    }

    CGFloat nubH = h * 0.36;
    _nub.path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(bodyW + nubGap, (h - nubH) / 2, nubW, nubH)
                                      byRoundingCorners:UIRectCornerTopRight | UIRectCornerBottomRight
                                            cornerRadii:CGSizeMake(nubW, nubW)].CGPath;
    _nub.fillColor = [base colorWithAlphaComponent:0.45].CGColor;

    _fill.path = [UIBezierPath bezierPathWithRoundedRect:fillRect cornerRadius:fillRadius].CGPath;
    _fill.fillColor = tint.CGColor;

    // Percent text inside (two copies, colour flips at the fill edge)
    BOOL showText = kShowPercentInside;
    _inLabel.hidden = _outLabel.hidden = !showText;
    CGFloat boltW = h * 0.42, boltH = h * 0.70;
    CGFloat textX = 0, textW = bodyW;
    if (self.charging && showText) { textX = boltW + 2; textW = bodyW - textX; }

    if (showText) {
        NSString *txt = [NSString stringWithFormat:@"%d", (int)lround(p * 100)];
        UIFont *font = [UIFont monospacedDigitSystemFontOfSize:h * 0.64 weight:UIFontWeightBold];
        for (UILabel *l in @[_inLabel, _outLabel]) {
            l.text = txt;
            l.font = font;
            l.frame = CGRectMake(textX, 0, textW, h);
        }
        _inLabel.textColor = contrastColor(tint);
        _outLabel.textColor = base;
        CGFloat edge = CGRectGetMaxX(fillRect) - textX;
        _inMask.frame  = CGRectMake(0, 0, MAX(edge, 0), h);
        _outMask.frame = CGRectMake(MAX(edge, 0), 0, textW, h);
    }

    // Bolt
    _bolt.hidden = !self.charging;
    if (self.charging) {
        CGFloat bx = showText ? 3.0 : (bodyW - boltW) / 2;
        CGFloat by = (h - boltH) / 2;
        UIBezierPath *bp = [UIBezierPath bezierPath];
        CGPoint pts[6] = {{0.60,0},{0.08,0.58},{0.45,0.58},{0.35,1.0},{0.92,0.38},{0.55,0.38}};
        for (int i = 0; i < 6; i++) {
            CGPoint q = CGPointMake(bx + pts[i].x * boltW, by + pts[i].y * boltH);
            if (i == 0) [bp moveToPoint:q]; else [bp addLineToPoint:q];
        }
        [bp closePath];
        _bolt.path = bp.CGPath;
        _bolt.fillColor = (p > 0.25 ? contrastColor(tint) : base).CGColor;
    }

    // Charging pulse
    if (self.charging) {
        if (![_fill animationForKey:@"pulse"]) {
            CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"opacity"];
            a.fromValue = @1.0; a.toValue = @0.72;
            a.duration = 1.2; a.autoreverses = YES; a.repeatCount = HUGE_VALF;
            a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            [_fill addAnimation:a forKey:@"pulse"];
        }
    } else {
        [_fill removeAnimationForKey:@"pulse"];
    }

    [CATransaction commit];
}
@end

@interface _UIBatteryView : UIView
- (void)ios26_sync;
@end

static const void *kOurViewKey = &kOurViewKey;

%hook _UIBatteryView

- (void)layoutSubviews {
    %orig;
    [self ios26_sync];
}

- (void)setChargePercent:(double)p {
    %orig;
    [self ios26_sync];
}

- (void)setChargingState:(NSInteger)s {
    %orig;
    [self ios26_sync];
}

- (void)setSaverModeActive:(BOOL)b {
    %orig;
    [self ios26_sync];
}

%new
- (void)ios26_sync {
    I26BatteryView *ours = objc_getAssociatedObject(self, kOurViewKey);
    if (!ours) {
        ours = [[I26BatteryView alloc] initWithFrame:self.bounds];
        objc_setAssociatedObject(self, kOurViewKey, ours, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [self addSubview:ours];
    }
    ours.frame = self.bounds;
    [self bringSubviewToFront:ours];

    for (UIView *v in self.subviews) { if (v != ours) v.hidden = YES; }
    for (CALayer *l in self.layer.sublayers) { if (l != ours.layer) l.hidden = YES; }

    ours.percent  = numForKey(self, @"chargePercent", 1.0);
    ours.charging = numForKey(self, @"chargingState", 0) != 0;
    ours.lowPower = numForKey(self, @"saverModeActive", 0) != 0;

    UIColor *fc = nil;
    if ([self respondsToSelector:NSSelectorFromString(@"fillColor")]) {
        @try { fc = [self valueForKey:@"fillColor"]; } @catch (__unused NSException *e) {}
    }
    ours.baseColor = [fc isKindOfClass:UIColor.class] ? fc : UIColor.whiteColor;
    [ours update];
}

%end

%ctor {
    NSLog(@"[iOS26Battery] loaded");
}
