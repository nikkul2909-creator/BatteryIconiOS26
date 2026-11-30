#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

// Приватные интерфейсы CoreAnimation и UIKitCore
@interface CABackdropLayer : CALayer
@property (assign) BOOL windowServerAware;
@property (copy) NSString *groupName;
@end

@interface CAFilter : NSObject
+ (instancetype)filterWithType:(NSString *)type;
- (void)setValue:(id)value forKey:(NSString *)key;
@end

@interface _UIBatteryView : UIView
@property (nonatomic, strong) CALayer *bodyLayer;
@property (nonatomic, strong) CALayer *fillLayer;
@property (nonatomic, strong) CALayer *pinLayer;
@property (nonatomic, strong) UILabel *percentageLabel;
@property (nonatomic, strong) UIImageView *boltImageView;
@property (nonatomic, assign) BOOL chargingState;
@property (nonatomic, assign) BOOL saverModeActive;
@property (nonatomic, assign) CGFloat chargePercent;
@property (nonatomic, copy) UIColor *fillColor;
@property (nonatomic, copy) UIColor *bodyColor;
@property (nonatomic, copy) UIColor *pinColor;
- (void)_updateBodyColors;
- (void)_updateFillLayer;
- (void)_updatePercentage;
@end

static char kGlassBackdropKey;
static char kGlassRimLayerKey;

%hook _UIBatteryView

- (void)layoutSubviews {
    %orig;
    
    if (!self.bodyLayer) return;
    
    // 1. Геометрия капсулы iOS 26 (более вытянутая и плавная форма)
    CGRect bodyBounds = self.bodyLayer.bounds;
    CGFloat cornerRadius = bodyBounds.size.height * 0.38;
    
    self.bodyLayer.cornerRadius = cornerRadius;
    self.bodyLayer.cornerCurve = kCACornerCurveContinuous;
    self.bodyLayer.masksToBounds = YES;
    
    // 2. Внедряем живой CABackdropLayer (настоящий эффект Liquid Glass)
    CABackdropLayer *glassLayer = objc_getAssociatedObject(self, &kGlassBackdropKey);
    if (!glassLayer) {
        glassLayer = [CABackdropLayer layer];
        glassLayer.windowServerAware = YES;
        
        // Применяем размытие и повышение насыщенности фона как в iOS 26
        CAFilter *blurFilter = [CAFilter filterWithType:@"gaussianBlur"];
        [blurFilter setValue:@6.0 forKey:@"inputRadius"];
        [blurFilter setValue:@YES forKey:@"inputNormalizeEdges"];
        
        CAFilter *saturateFilter = [CAFilter filterWithType:@"colorSaturate"];
        [saturateFilter setValue:@1.4 forKey:@"inputAmount"];
        
        glassLayer.filters = @[blurFilter, saturateFilter];
        [self.bodyLayer insertSublayer:glassLayer atIndex:0];
        objc_setAssociatedObject(self, &kGlassBackdropKey, glassLayer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    glassLayer.frame = bodyBounds;
    glassLayer.cornerRadius = cornerRadius;
    glassLayer.cornerCurve = kCACornerCurveContinuous;
    
    // 3. Стеклянный кант / блик по краям капсулы (Rim Light из iOS 26)
    CAShapeLayer *rimLayer = objc_getAssociatedObject(self, &kGlassRimLayerKey);
    if (!rimLayer) {
        rimLayer = [CAShapeLayer layer];
        rimLayer.fillColor = [UIColor clearColor].CGColor;
        rimLayer.lineWidth = 1.0;
        [self.bodyLayer addSublayer:rimLayer];
        objc_setAssociatedObject(self, &kGlassRimLayerKey, rimLayer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    rimLayer.frame = bodyBounds;
    rimLayer.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(bodyBounds, 0.5, 0.5) cornerRadius:cornerRadius].CGPath;
    
    // Адаптация цвета стекла под светлый или темный статус-бар
    BOOL isLightContent = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    if (isLightContent) {
        self.bodyLayer.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14].CGColor;
        rimLayer.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.42].CGColor;
        if (self.pinLayer) self.pinLayer.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
    } else {
        self.bodyLayer.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.10].CGColor;
        rimLayer.strokeColor = [UIColor colorWithWhite:0.0 alpha:0.28].CGColor;
        if (self.pinLayer) self.pinLayer.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.35].CGColor;
    }
    
    // 4. Скругление внутренней шкалы заряда с отступом 1.5pt от стекла
    if (self.fillLayer) {
        CGFloat fillRadius = MAX(2.0, cornerRadius - 1.5);
        self.fillLayer.cornerRadius = fillRadius;
        self.fillLayer.cornerCurve = kCACornerCurveContinuous;
    }
    
    // 5. Плюсовой контакт справа (более аккуратный и скругленный)
    if (self.pinLayer) {
        self.pinLayer.cornerRadius = 1.2;
        self.pinLayer.cornerCurve = kCACornerCurveContinuous;
    }
}

- (void)_updateBodyColors {
    %orig;
    // Переопределяем стандартную мутную подложку iOS 17 на прозрачное стекло
    BOOL isLightContent = (self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark);
    self.bodyLayer.backgroundColor = isLightContent 
        ? [UIColor colorWithWhite:1.0 alpha:0.14].CGColor 
        : [UIColor colorWithWhite:0.0 alpha:0.10].CGColor;
}

- (void)_updatePercentage {
    %orig;
    if (self.percentageLabel) {
        // Округлый системный шрифт SF Pro Rounded, как в статус-баре iOS 26
        CGFloat fontSize = 10.5;
        UIFont *baseFont = [UIFont systemFontOfSize:fontSize weight:UIFontWeightBold];
        UIFontDescriptor *roundedDesc = [baseFont.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
        if (roundedDesc) {
            self.percentageLabel.font = [UIFont fontWithDescriptor:roundedDesc size:fontSize];
        }
    }
}

%end
