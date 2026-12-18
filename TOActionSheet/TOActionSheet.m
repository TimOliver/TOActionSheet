//
//  TOActionSheet.m
//
//  Copyright 2015-2026 Timothy Oliver. All rights reserved.
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to
//  deal in the Software without restriction, including without limitation the
//  rights to use, copy, modify, merge, publish, distribute, sublicense, and/or
//  sell copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
//  OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
//  WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR
//  IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

#import "TOActionSheet.h"

typedef NS_ENUM(NSInteger, TOActionSheetArrowDirection) {
    TOActionSheetArrowDirectionNone,
    TOActionSheetArrowDirectionDown,
    TOActionSheetArrowDirectionLeft,
    TOActionSheetArrowDirectionUp,
    TOActionSheetArrowDirectionRight
};

static const CGFloat kTOActionSheetButtonHeight     = 56.0f;
static const CGFloat kTOActionSheetDefaultWidth     = 300.0f;
static const CGFloat kTOActionSheetBorderRadius     = 15.0f;
static const CGFloat kTOActionSheetTitlePadding     = 15.0f;
static const CGFloat kTOActionSheetCompactMargin    = 20.0f;
static const CGFloat kTOActionSheetArrowBase        = 36.0f;
static const CGFloat kTOActionSheetArrowHeight      = 13.0f;
static const CGFloat kTOActionSheetScreenPadding    = 20.0f;
static const CGFloat kTOActionSheetIconTitleInset   = 50.0f;
static const NSInteger kTOActionSheetIconViewTag    = 123;

// -------------------------------------------------------------------------------

/* A button that can inset its title without relying on the deprecated `titleEdgeInsets`. */
@interface TOActionSheetButton : UIButton
@property (nonatomic, assign) UIEdgeInsets titleInsets;
@end

@implementation TOActionSheetButton

- (void)setTitleInsets:(UIEdgeInsets)titleInsets
{
    _titleInsets = titleInsets;
    [self setNeedsLayout];
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    if (UIEdgeInsetsEqualToEdgeInsets(self.titleInsets, UIEdgeInsetsZero)) {
        return;
    }

    // Re-position the title within the inset region, honoring the content alignment
    UILabel *titleLabel = self.titleLabel;
    CGRect availableRect = UIEdgeInsetsInsetRect(self.bounds, self.titleInsets);
    CGSize size = [titleLabel sizeThatFits:availableRect.size];
    size.width = MIN(size.width, CGRectGetWidth(availableRect));
    size.height = MIN(size.height, CGRectGetHeight(availableRect));

    CGRect frame = (CGRect){CGPointZero, size};
    frame.origin.y = floor(CGRectGetMidY(availableRect) - (size.height * 0.5f));
    switch (self.effectiveContentHorizontalAlignment) {
        case UIControlContentHorizontalAlignmentLeft:
            frame.origin.x = CGRectGetMinX(availableRect);
            break;
        case UIControlContentHorizontalAlignmentRight:
            frame.origin.x = CGRectGetMaxX(availableRect) - size.width;
            break;
        default:
            frame.origin.x = floor(CGRectGetMidX(availableRect) - (size.width * 0.5f));
            break;
    }
    titleLabel.frame = frame;
}

@end

// -------------------------------------------------------------------------------

@interface TOActionSheet ()

/* The width of this action sheet */
@property (nonatomic, assign) CGFloat width;

/* The elements we can use to align the popup sheet */
@property (nonatomic, assign) CGRect targetRect;
@property (nonatomic, strong, nullable) UIView *targetView;
@property (nonatomic, weak, nullable) UIView *parentView;
@property (nonatomic, strong, nullable) UIBarButtonItem *targetButtonItem;

/* The titles, icons (or NSNull) and blocks for each button. These three arrays are always the same length. */
@property (nonatomic, strong) NSMutableArray<NSString *> *buttonTitles;
@property (nonatomic, strong) NSMutableArray *buttonIcons;
@property (nonatomic, strong) NSMutableArray *buttonBlocks;

@property (nonatomic, copy, nullable) NSString *destructiveTitle;
@property (nonatomic, strong, nullable) UIImage *destructiveIcon;
@property (nonatomic, copy, nullable) void (^destructiveBlock)(void);

/* The views of each button */
@property (nonatomic, strong) NSMutableArray<UIButton *> *buttonViews;
@property (nonatomic, strong) UIButton *cancelButton;
@property (nonatomic, strong, nullable) UIButton *destructiveButton;
@property (nonatomic, strong) NSMutableArray<UIView *> *separatorViews;

/* The views used to construct the view hierarchy */
@property (nonatomic, strong, nullable) UIView *containerView;
@property (nonatomic, strong, nullable) UIView *headerBackgroundView;
@property (nonatomic, strong, nullable) UIImageView *arrowImageView;

/* Determine whether we need to be in regular or compact traits */
@property (nonatomic, readonly) BOOL compactLayout;

/* Work out if the header view will be visible */
@property (nonatomic, readonly) BOOL headerIsVisible;

/* Work out the best direction and placement of the popup when in regular (ie iPad) mode. */
@property (nonatomic, readonly) CGRect presentationRect;

/* The direction of the arrow graphic in regular mode */
@property (nonatomic, assign) TOActionSheetArrowDirection arrowDirection;

/* State tracking for dismissal and size changes */
@property (nonatomic, assign) BOOL isDismissing;
@property (nonatomic, assign) CGSize lastLayoutSize;
@property (nonatomic, assign) NSInteger sizeTransitionCount;

@end

@implementation TOActionSheet

#pragma mark - Class Creation -

- (instancetype)initWithFrame:(CGRect)frame
{
    if (self = [super initWithFrame:frame]) {
        [self setUp];
    }

    return self;
}

- (instancetype)initWithStyle:(TOActionSheetStyle)style
{
    if (self = [self initWithFrame:CGRectZero]) {
        self.style = style;
    }

    return self;
}

- (instancetype)initWithHeaderView:(UIView *)headerView
{
    if (self = [self initWithFrame:CGRectZero]) {
        _headerView = headerView;
    }

    return self;
}

- (instancetype)initWithTitle:(NSString *)title
{
    if (self = [self initWithFrame:CGRectZero]) {
        _title = [title copy];
    }

    return self;
}

- (void)setUp
{
    _buttonTitles = [NSMutableArray array];
    _buttonIcons = [NSMutableArray array];
    _buttonBlocks = [NSMutableArray array];
    _buttonViews = [NSMutableArray array];
    _separatorViews = [NSMutableArray array];

    //Set initial theming properties
    _buttonFont = [UIFont systemFontOfSize:18.0f];
    _titleFont = [UIFont systemFontOfSize:15.0f];
    _cancelButtonFont = [UIFont boldSystemFontOfSize:18.0f];
    _cancelButtonTitle = NSLocalizedStringFromTableInBundle(@"Cancel", @"TOActionSheetLocalizable",
                                                            [TOActionSheet resourceBundle], @"Cancel Button");
    [self setColorsForStyle:_style];

    // Keep VoiceOver focus inside the sheet while it is visible
    self.accessibilityViewIsModal = YES;
}

+ (NSBundle *)resourceBundle
{
#if SWIFT_PACKAGE
    return SWIFTPM_MODULE_BUNDLE;
#else
    // When the source is compiled directly into an app or framework, the localizations live alongside this class.
    return [NSBundle bundleForClass:[TOActionSheet class]];
#endif
}

- (void)setColorsForStyle:(TOActionSheetStyle)style
{
    if (style == TOActionSheetStyleDark) {
        _buttonBackgroundColor              = [UIColor colorWithWhite:0.3f alpha:1.0f];
        _buttonTextColor                    = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _buttonTappedBackgroundColor        = [UIColor colorWithRed:44.0f/255.0f green:130.0f/255.0f blue:170.0f/255.0f alpha:1.0f];
        _buttonTappedTextColor              = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _cancelButtonBackgroundColor        = [UIColor colorWithWhite:0.25f alpha:1.0f];
        _cancelButtonTextColor              = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _cancelButtonTappedBackgroundColor  = [UIColor colorWithWhite:0.15f alpha:1.0f];
        _cancelButtonTappedTextColor        = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _destructiveButtonBackgroundColor   = [UIColor colorWithRed:0.8f green:0.15f blue:0.15f alpha:1.0f];
        _destructiveButtonTextColor         = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _destructiveButtonTappedBackgroundColor = [UIColor colorWithRed:0.6f green:0.0f blue:0.0f alpha:1.0f];
        _destructiveButtonTappedTextColor   = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _buttonSeparatorColor               = [UIColor colorWithWhite:0.4f alpha:1.0f];
        _headerBackgroundColor              = [UIColor colorWithWhite:0.25f alpha:1.0f];
        _dimmingViewAlpha                   = 0.0f;
        _titleColor                         = [UIColor colorWithWhite:0.85f alpha:1.0f];
        _shadowOpacity                      = 0.4f;
        _shadowRadius                       = 100.0f;
    }
    else {
        _buttonBackgroundColor              = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _buttonTextColor                    = [UIColor colorWithWhite:0.0f alpha:1.0f];
        _buttonTappedBackgroundColor        = [UIColor colorWithRed:82.0f/255.0f green:200.0f/255.0f blue:255.0f/255.0f alpha:1.0f];
        _buttonTappedTextColor              = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _cancelButtonBackgroundColor        = [UIColor colorWithWhite:0.3f alpha:1.0f];
        _cancelButtonTextColor              = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _cancelButtonTappedBackgroundColor  = [UIColor colorWithWhite:0.25f alpha:1.0f];
        _cancelButtonTappedTextColor        = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _destructiveButtonBackgroundColor   = [UIColor colorWithRed:1.0f green:0.0f blue:0.0f alpha:1.0f];
        _destructiveButtonTextColor         = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _destructiveButtonTappedBackgroundColor = [UIColor colorWithRed:0.8f green:0.0f blue:0.0f alpha:1.0f];
        _destructiveButtonTappedTextColor   = [UIColor colorWithWhite:1.0f alpha:1.0f];
        _buttonSeparatorColor               = [UIColor colorWithWhite:0.9f alpha:1.0f];
        _headerBackgroundColor              = [UIColor colorWithWhite:0.97f alpha:1.0f];
        _dimmingViewAlpha                   = 0.0f;
        _titleColor                         = [UIColor blackColor];
        _shadowOpacity                      = 0.25f;
        _shadowRadius                       = 100.0f;
    }
}

#pragma mark - Layout -

- (void)layoutSubviews
{
    [super layoutSubviews];

    // Nothing to lay out until the sheet has been presented
    if (self.containerView == nil) {
        return;
    }

    // Detect size changes (rotation, split view, Stage Manager) while on screen
    CGSize size = self.bounds.size;
    BOOL sizeChanged = !CGSizeEqualToSize(self.lastLayoutSize, CGSizeZero) &&
                       !CGSizeEqualToSize(self.lastLayoutSize, size);
    self.lastLayoutSize = size;

    [self setUpContainerWidth];

    CGFloat bottomInset = self.safeAreaInsets.bottom;

    CGRect frame = CGRectZero;
    if (self.compactLayout) {
        self.arrowImageView.hidden = YES;

        frame = self.cancelButton.frame;
        frame.size.width = self.width;
        frame.origin.x = (CGRectGetWidth(self.bounds) - frame.size.width) * 0.5f;
        frame.origin.y = (CGRectGetHeight(self.bounds) - (kTOActionSheetCompactMargin + bottomInset)) - frame.size.height;
        self.cancelButton.frame = frame;

        frame = self.containerView.frame;
        frame.size.width = self.width;
        frame.origin.x = (CGRectGetWidth(self.bounds) - frame.size.width) * 0.5f;
        frame.origin.y = (self.cancelButton.frame.origin.y - kTOActionSheetCompactMargin) - frame.size.height;
        self.containerView.frame = frame;
    }
    else {
        //make sure the frame is reset to standard
        frame = self.containerView.frame;
        frame.size.width = self.width;
        self.containerView.frame = frame;

        CGRect presentationRect = self.presentationRect;
        TOActionSheetArrowDirection direction = [self bestArrowDirectionForPresentationRect:presentationRect];
        if (direction != self.arrowDirection) {
            self.arrowDirection = direction;

            if (direction != TOActionSheetArrowDirectionNone) {
                if (self.arrowImageView == nil) {
                    self.arrowImageView = [[UIImageView alloc] init];
                    [self.containerView addSubview:self.arrowImageView];
                }

                UIColor *arrowColor = [self bestColorForArrowWithDirection:direction];
                self.arrowImageView.image = [self arrowImageForDirection:direction color:arrowColor];
                self.arrowImageView.frame = (CGRect){CGPointZero, self.arrowImageView.image.size};
            }
        }

        BOOL hasArrow = (self.arrowDirection != TOActionSheetArrowDirectionNone);
        self.arrowImageView.hidden = !hasArrow;
        self.containerView.frame = [self frameOfContainerViewWithArrowDirection:self.arrowDirection presentationRect:presentationRect];
        if (hasArrow) {
            self.arrowImageView.frame = [self frameOfArrowViewWithDirection:self.arrowDirection presentationRect:presentationRect];
        }
    }

    self.cancelButton.hidden = !self.compactLayout;

    //set up shadows for these elements
    if (self.shadowOpacity > 0.0f) {
        [self configureShadowForView:self.containerView];
        [self configureShadowForView:self.cancelButton];
    }

    // The popover's target will have moved, so briefly hide while things settle
    if (sizeChanged && !self.compactLayout && !self.isDismissing) {
        [self presentViewAfterSizeTransition];
    }
}

- (void)configureShadowForView:(UIView *)view
{
    CALayer *layer = view.layer;
    layer.shadowColor = [UIColor blackColor].CGColor;
    layer.shadowOpacity = self.shadowOpacity;
    layer.shadowRadius = self.shadowRadius;
    layer.shadowOffset = CGSizeZero;
    layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:view.bounds
                                                  cornerRadius:kTOActionSheetBorderRadius].CGPath;
}

- (void)presentViewAfterSizeTransition
{
    self.hidden = YES;

    // Only the most recent size change should re-show the sheet
    NSInteger transitionCount = ++self.sizeTransitionCount;

    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55f * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (strongSelf == nil || strongSelf.isDismissing || transitionCount != strongSelf.sizeTransitionCount) {
            return;
        }

        [strongSelf setNeedsLayout];
        [strongSelf layoutIfNeeded];

        strongSelf.hidden = NO;
        strongSelf.alpha = 0.0f;
        [UIView animateWithDuration:0.1f animations:^{
            strongSelf.alpha = 1.0f;
        }];
    });
}

#pragma mark - Image Rendering -

- (UIImage *)imageWithSize:(CGSize)size drawing:(void (^)(CGContextRef context))drawing
{
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat formatForTraitCollection:self.traitCollection];
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *rendererContext) {
        drawing(rendererContext.CGContext);
    }];
}

- (UIImage *)buttonBackgroundImageWithColor:(UIColor *)color roundedTop:(BOOL)roundedTop roundedBottom:(BOOL)roundedBottom
{
    //Set canvas size
    CGRect rect = CGRectMake(0, 0, (kTOActionSheetBorderRadius * 2) + 1, (kTOActionSheetBorderRadius * 2) + 1);

    //Calculate which corners need rounding
    UIRectCorner corners = 0;
    if (roundedTop) {
        corners |= (UIRectCornerTopLeft | UIRectCornerTopRight);
    }

    if (roundedBottom) {
        corners |= (UIRectCornerBottomLeft | UIRectCornerBottomRight);
    }

    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect
                                               byRoundingCorners:corners
                                                     cornerRadii:(CGSize){kTOActionSheetBorderRadius, kTOActionSheetBorderRadius}];

    //Render the image
    UIImage *image = [self imageWithSize:rect.size drawing:^(CGContextRef context) {
        [color setFill];
        [path fill];
    }];

    //Set the image as resizable and return
    UIEdgeInsets edgeInsets = (UIEdgeInsets){kTOActionSheetBorderRadius, kTOActionSheetBorderRadius, kTOActionSheetBorderRadius, kTOActionSheetBorderRadius};
    return [image resizableImageWithCapInsets:edgeInsets];
}

- (UIImage *)arrowImageForDirection:(TOActionSheetArrowDirection)direction color:(UIColor *)color
{
    CGSize size = CGSizeZero;
    if (direction == TOActionSheetArrowDirectionDown || direction == TOActionSheetArrowDirectionUp) {
        size = (CGSize){kTOActionSheetArrowBase, kTOActionSheetArrowHeight};
    }
    else {
        size = (CGSize){kTOActionSheetArrowHeight, kTOActionSheetArrowBase};
    }

    CGRect arrowRect = (CGRect){CGPointZero, size};

    return [self imageWithSize:size drawing:^(CGContextRef context) {
        CGMutablePathRef arrowPath = CGPathCreateMutable();

        switch (direction) {
            case TOActionSheetArrowDirectionDown:
                CGPathMoveToPoint(arrowPath, NULL, CGRectGetMinX(arrowRect), CGRectGetMinY(arrowRect));
                CGPathAddCurveToPoint(arrowPath, NULL,
                                      CGRectGetMinX(arrowRect)+10.0f, CGRectGetMinY(arrowRect),
                                      CGRectGetMidX(arrowRect)-6.0f, CGRectGetMaxY(arrowRect),
                                      CGRectGetMidX(arrowRect), CGRectGetMaxY(arrowRect));
                CGPathAddCurveToPoint(arrowPath, NULL,
                                      CGRectGetMidX(arrowRect)+6.0f, CGRectGetMaxY(arrowRect),
                                      CGRectGetMaxX(arrowRect)-10.0f, CGRectGetMinY(arrowRect),
                                      CGRectGetMaxX(arrowRect), CGRectGetMinY(arrowRect));
                break;
            case TOActionSheetArrowDirectionUp:
                CGPathMoveToPoint(arrowPath, NULL, CGRectGetMinX(arrowRect), CGRectGetMaxY(arrowRect));
                CGPathAddCurveToPoint(arrowPath, NULL,
                                      CGRectGetMinX(arrowRect)+10.0f, CGRectGetMaxY(arrowRect),
                                      CGRectGetMidX(arrowRect)-6.0f, CGRectGetMinY(arrowRect),
                                      CGRectGetMidX(arrowRect), CGRectGetMinY(arrowRect));
                CGPathAddCurveToPoint(arrowPath, NULL,
                                      CGRectGetMidX(arrowRect)+6.0f, CGRectGetMinY(arrowRect),
                                      CGRectGetMaxX(arrowRect)-10.0f, CGRectGetMaxY(arrowRect),
                                      CGRectGetMaxX(arrowRect), CGRectGetMaxY(arrowRect));
                break;
            case TOActionSheetArrowDirectionRight:
                CGPathMoveToPoint(arrowPath, NULL, CGRectGetMinX(arrowRect), CGRectGetMinY(arrowRect));
                CGPathAddCurveToPoint(arrowPath, NULL,
                                      CGRectGetMinX(arrowRect), CGRectGetMinY(arrowRect)+10.0f,
                                      CGRectGetMaxX(arrowRect), CGRectGetMidY(arrowRect)-6.0f,
                                      CGRectGetMaxX(arrowRect), CGRectGetMidY(arrowRect));
                CGPathAddCurveToPoint(arrowPath, NULL,
                                      CGRectGetMaxX(arrowRect), CGRectGetMidY(arrowRect)+6.0f,
                                      CGRectGetMinX(arrowRect), CGRectGetMaxY(arrowRect)-10.0f,
                                      CGRectGetMinX(arrowRect), CGRectGetMaxY(arrowRect));
                break;
            case TOActionSheetArrowDirectionLeft:
            default:
                CGPathMoveToPoint(arrowPath, NULL, CGRectGetMaxX(arrowRect), CGRectGetMinY(arrowRect));
                CGPathAddCurveToPoint(arrowPath, NULL,
                                      CGRectGetMaxX(arrowRect), CGRectGetMinY(arrowRect)+10.0f,
                                      CGRectGetMinX(arrowRect), CGRectGetMidY(arrowRect)-6.0f,
                                      CGRectGetMinX(arrowRect), CGRectGetMidY(arrowRect));
                CGPathAddCurveToPoint(arrowPath, NULL,
                                      CGRectGetMinX(arrowRect), CGRectGetMidY(arrowRect)+6.0f,
                                      CGRectGetMaxX(arrowRect), CGRectGetMaxY(arrowRect)-10.0f,
                                      CGRectGetMaxX(arrowRect), CGRectGetMaxY(arrowRect));
                break;
        }

        CGContextSetFillColorWithColor(context, color.CGColor);
        CGContextAddPath(context, arrowPath);
        CGContextFillPath(context);
        CGPathRelease(arrowPath);
    }];
}

#pragma mark - Action Sheet Views Set-up -

- (TOActionSheetButton *)makeButtonWithTitle:(NSString *)title
{
    TOActionSheetButton *button = [TOActionSheetButton buttonWithType:UIButtonTypeCustom];
    button.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    button.frame = CGRectMake(0.0f, 0.0f, self.width, kTOActionSheetButtonHeight);
    [button setTitle:title forState:UIControlStateNormal];
    return button;
}

- (void)configureContentOfButton:(TOActionSheetButton *)button icon:(nullable UIImage *)icon tintColor:(UIColor *)tintColor
{
    BOOL alignRight = (self.contentstyle == TOActionSheetContentStyleRight);

    switch (self.contentstyle) {
        case TOActionSheetContentStyleLeft:
            button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
            button.titleInsets = UIEdgeInsetsMake(0, kTOActionSheetTitlePadding, 0, 0);
            break;
        case TOActionSheetContentStyleRight:
            button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;
            button.titleInsets = UIEdgeInsetsMake(0, 0, 0, kTOActionSheetTitlePadding);
            break;
        default:
            button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentCenter;
            break;
    }

    if (icon == nil) {
        return;
    }

    UIImageView *iconView = [[UIImageView alloc] initWithImage:[icon imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]];
    iconView.tag = kTOActionSheetIconViewTag;
    iconView.tintColor = tintColor;

    CGSize iconSize = iconView.frame.size;
    CGFloat padding = floor((CGRectGetHeight(button.frame) - iconSize.height) * 0.5f);
    CGRect frame = CGRectMake(padding, padding, iconSize.width, iconSize.height);
    if (alignRight) {
        frame.origin.x = CGRectGetWidth(button.frame) - (padding + iconSize.width);
        iconView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    }
    iconView.frame = frame;
    [button addSubview:iconView];

    if (self.contentstyle == TOActionSheetContentStyleLeft) {
        button.titleInsets = UIEdgeInsetsMake(0, kTOActionSheetIconTitleInset, 0, 0);
    } else if (alignRight) {
        button.titleInsets = UIEdgeInsetsMake(0, 0, 0, kTOActionSheetIconTitleInset);
    }
}

- (void)setUpRegularButtons
{
    BOOL headerIsVisible = self.headerIsVisible;
    BOOL hasDestructiveButton = (self.destructiveTitle.length > 0);
    NSUInteger numberOfButtons = self.buttonTitles.count;

    //Set up each of the regular buttons
    self.buttonViews = [NSMutableArray arrayWithCapacity:numberOfButtons];
    for (NSUInteger i = 0; i < numberOfButtons; i++) {
        TOActionSheetButton *button = [self makeButtonWithTitle:self.buttonTitles[i]];
        button.titleLabel.font = self.buttonFont;
        [button setTitleColor:self.buttonTextColor forState:UIControlStateNormal];
        [button setTitleColor:self.buttonTappedTextColor forState:UIControlStateHighlighted];

        [button addTarget:self action:@selector(buttonTapped:) forControlEvents:UIControlEventTouchUpInside];
        [button addTarget:self action:@selector(buttonTapDown:) forControlEvents:UIControlEventTouchDown|UIControlEventTouchDragEnter];
        [button addTarget:self action:@selector(buttonTapUp:) forControlEvents:UIControlEventTouchDragExit|UIControlEventTouchUpInside|UIControlEventTouchCancel];
        [self.buttonViews addObject:button];

        id icon = self.buttonIcons[i];
        [self configureContentOfButton:button
                                  icon:(icon == [NSNull null]) ? nil : icon
                             tintColor:self.buttonTextColor];

        // Round the top of the first button if there's no header above it,
        // and the bottom of the last button if there's no destructive button below it
        BOOL roundedTop = (i == 0 && !headerIsVisible);
        BOOL roundedBottom = (i == numberOfButtons - 1 && !hasDestructiveButton);
        UIImage *background = [self buttonBackgroundImageWithColor:self.buttonBackgroundColor roundedTop:roundedTop roundedBottom:roundedBottom];
        UIImage *backgroundPressed = [self buttonBackgroundImageWithColor:self.buttonTappedBackgroundColor roundedTop:roundedTop roundedBottom:roundedBottom];
        [button setBackgroundImage:background forState:UIControlStateNormal];
        [button setBackgroundImage:backgroundPressed forState:UIControlStateHighlighted];
    }
}

- (void)setUpCancelButton
{
    self.cancelButton = [self makeButtonWithTitle:self.cancelButtonTitle];
    self.cancelButton.titleLabel.font = self.cancelButtonFont;

    UIImage *backgroundImage = [self buttonBackgroundImageWithColor:self.cancelButtonBackgroundColor roundedTop:YES roundedBottom:YES];
    [self.cancelButton setBackgroundImage:backgroundImage forState:UIControlStateNormal];
    [self.cancelButton setTitleColor:self.cancelButtonTextColor forState:UIControlStateNormal];

    UIImage *backgroundTappedImage = [self buttonBackgroundImageWithColor:self.cancelButtonTappedBackgroundColor roundedTop:YES roundedBottom:YES];
    [self.cancelButton setBackgroundImage:backgroundTappedImage forState:UIControlStateHighlighted];
    [self.cancelButton setTitleColor:self.cancelButtonTappedTextColor forState:UIControlStateHighlighted];

    [self.cancelButton addTarget:self action:@selector(buttonTapped:) forControlEvents:UIControlEventTouchUpInside];

    [self addSubview:self.cancelButton];
}

- (void)setUpDestructiveButton
{
    if (self.destructiveTitle.length == 0) {
        return;
    }

    TOActionSheetButton *button = [self makeButtonWithTitle:self.destructiveTitle];
    button.titleLabel.font = self.buttonFont;
    [button setTitleColor:self.destructiveButtonTextColor forState:UIControlStateNormal];
    [button setTitleColor:self.destructiveButtonTappedTextColor forState:UIControlStateHighlighted];
    [self configureContentOfButton:button icon:self.destructiveIcon tintColor:self.destructiveButtonTextColor];

    BOOL roundedTop = (self.buttonTitles.count == 0 && !self.headerIsVisible);
    UIImage *backgroundImage = [self buttonBackgroundImageWithColor:self.destructiveButtonBackgroundColor roundedTop:roundedTop roundedBottom:YES];
    [button setBackgroundImage:backgroundImage forState:UIControlStateNormal];

    UIImage *backgroundTappedImage = [self buttonBackgroundImageWithColor:self.destructiveButtonTappedBackgroundColor roundedTop:roundedTop roundedBottom:YES];
    [button setBackgroundImage:backgroundTappedImage forState:UIControlStateHighlighted];

    [button addTarget:self action:@selector(buttonTapped:) forControlEvents:UIControlEventTouchUpInside];
    self.destructiveButton = button;
}

- (void)setUpSeparators
{
    // Separators go between each regular button, and between the header and the first button.
    // (The destructive button has its own color, so it doesn't need one.)
    NSInteger numberOfButtons = (NSInteger)self.buttonTitles.count;
    NSInteger numberOfSeparators = 0;
    if (numberOfButtons > 0) {
        numberOfSeparators = (numberOfButtons - 1) + (self.headerIsVisible ? 1 : 0);
    }

    CGFloat scale = self.traitCollection.displayScale;
    CGFloat lineHeight = 1.0f / MAX(scale, 1.0f);

    self.separatorViews = [NSMutableArray arrayWithCapacity:numberOfSeparators];
    for (NSInteger i = 0; i < numberOfSeparators; i++) {
        UIView *separatorView = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, self.width, lineHeight)];
        separatorView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        separatorView.backgroundColor = self.buttonSeparatorColor;
        [self.separatorViews addObject:separatorView];
    }
}

- (void)setUpHeaderView
{
    if (!self.headerIsVisible) {
        return;
    }

    // If there's nothing below the header, it needs to be rounded on the bottom too
    BOOL roundedBottom = (self.buttonTitles.count == 0 && self.destructiveTitle.length == 0);
    UIImage *backgroundImage = [self buttonBackgroundImageWithColor:self.headerBackgroundColor roundedTop:YES roundedBottom:roundedBottom];
    self.headerBackgroundView = [[UIImageView alloc] initWithImage:backgroundImage];
    self.headerBackgroundView.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    //Set up if a header view was supplied
    CGRect frame = CGRectZero;
    if (self.headerView) {
        frame = self.headerView.frame;
        frame.size.width = self.width;
        frame.origin = CGPointZero;
        self.headerView.frame = frame;
        self.headerBackgroundView.frame = frame;
        [self.headerBackgroundView addSubview:self.headerView];
        self.headerView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    }
    else { //set up a title label if just a title was supplied
        UILabel *titleLabel = [[UILabel alloc] init];
        titleLabel.text = self.title;
        titleLabel.font = self.titleFont;
        titleLabel.textColor = self.titleColor;
        titleLabel.textAlignment = NSTextAlignmentCenter;
        titleLabel.numberOfLines = 0;
        titleLabel.accessibilityTraits |= UIAccessibilityTraitHeader;
        titleLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;

        frame = titleLabel.frame;
        frame.size = [titleLabel sizeThatFits:(CGSize){self.width - (kTOActionSheetTitlePadding * 2.0f), CGFLOAT_MAX}];

        CGRect backgroundFrame = self.headerBackgroundView.frame;
        backgroundFrame.size.width = self.width;
        backgroundFrame.size.height = frame.size.height + (kTOActionSheetTitlePadding * 2.0f);
        self.headerBackgroundView.frame = backgroundFrame;

        frame.origin.x = floor((backgroundFrame.size.width - frame.size.width) * 0.5f);
        frame.origin.y = floor((backgroundFrame.size.height - frame.size.height) * 0.5f);
        titleLabel.frame = frame;

        [self.headerBackgroundView addSubview:titleLabel];
    }
}

- (void)setUpContainerWidth
{
    if (self.compactLayout == NO) {
        self.width = kTOActionSheetDefaultWidth;
        return;
    }

    CGFloat width = MIN(CGRectGetWidth(self.bounds), CGRectGetHeight(self.bounds));
    width -= 20.0f; //10 point padding on either side

    if (self.maximumCompactWidth > FLT_EPSILON) {
        width = MIN(self.maximumCompactWidth, width);
    }

    self.width = width;
}

- (void)setUpContainer
{
    //Create the container
    self.containerView = [[UIView alloc] init];
    CGRect frame = CGRectZero;
    frame.size.width = self.width;
    frame.size.height += self.headerBackgroundView.frame.size.height;
    frame.size.height += (self.buttonTitles.count * kTOActionSheetButtonHeight);
    frame.size.height += (self.destructiveButton.frame.size.height);
    self.containerView.frame = frame;

    //Lay out the elements in the container
    CGFloat height = 0.0f;

    //Add the header view
    if (self.headerBackgroundView) {
        [self.containerView addSubview:self.headerBackgroundView];
        height += self.headerBackgroundView.frame.size.height;
    }

    //Add the regular buttons
    for (UIButton *button in self.buttonViews) {
        frame = button.frame;
        frame.origin.y = height;
        button.frame = frame;
        [self.containerView addSubview:button];
        height += frame.size.height;
    }

    //Add the destructive button
    if (self.destructiveButton) {
        frame = self.destructiveButton.frame;
        frame.origin.y = height;
        self.destructiveButton.frame = frame;
        [self.containerView addSubview:self.destructiveButton];
    }

    //Add the separators
    if (self.headerBackgroundView) {
        height = self.headerBackgroundView.frame.size.height;
    }
    else {
        height = kTOActionSheetButtonHeight;
    }

    for (UIView *separatorView in self.separatorViews) {
        frame = separatorView.frame;
        frame.origin.y = height;
        separatorView.frame = frame;
        height += kTOActionSheetButtonHeight;
        [self.containerView addSubview:separatorView];
    }

    [self addSubview:self.containerView];
}

- (void)setUpDimmingView
{
    self.frame = self.parentView.bounds;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.backgroundColor = [UIColor colorWithWhite:0.0f alpha:self.dimmingViewAlpha];
    [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dimmingViewTapped:)]];
    [self.parentView addSubview:self];
}

#pragma mark - View Display -

- (void)showFromBarButtonItem:(UIBarButtonItem *)barButtonItem inView:(UIView *)view
{
    self.targetButtonItem = barButtonItem;
    self.parentView = view;
    [self show];
}

- (void)showFromRect:(CGRect)rect inView:(UIView *)view
{
    self.targetRect = rect;
    self.parentView = view;
    [self show];
}

- (void)showFromView:(UIView *)fromView inView:(UIView *)view
{
    self.targetView = fromView;
    self.parentView = view;
    [self show];
}

- (void)show
{
    //Ensure no errors occur if presented twice
    if (self.containerView || self.parentView == nil) {
        return;
    }

    //Set up ourselves
    [self setUpDimmingView];

    //Set up the width of the container
    [self setUpContainerWidth];

    //Set up various views in the container
    [self setUpRegularButtons];
    [self setUpCancelButton];
    [self setUpDestructiveButton];
    [self setUpHeaderView];
    [self setUpSeparators];
    [self setUpContainer];

    //Force a layout now to update the state
    [self setNeedsLayout];
    [self layoutIfNeeded];

    //Present the views
    if (self.compactLayout) {
        [self presentViewWithCompactAnimation];
    }
    else {
        [self presentViewWithRegularAnimation];
    }

    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self.containerView);
}

- (void)dismiss
{
    if (self.isDismissing) {
        return;
    }

    self.isDismissing = YES;
    self.userInteractionEnabled = NO;

    if (self.compactLayout) {
        [self dismissViewWithCompactAnimation];
    }
    else {
        [self dismissViewWithRegularAnimation];
    }
}

- (void)dismissalAnimationDidComplete
{
    [self removeFromSuperview];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil);
    if (self.actionSheetDismissedBlock) {
        self.actionSheetDismissedBlock();
    }
}

- (void)presentViewWithCompactAnimation
{
    CGFloat offset = CGRectGetHeight(self.bounds) - self.containerView.frame.origin.y;

    CGRect containerFrame = self.containerView.frame;
    self.containerView.frame = CGRectOffset(self.containerView.frame, 0.0f, offset);

    CGRect cancelButtonFrame = self.cancelButton.frame;
    self.cancelButton.frame = CGRectOffset(self.cancelButton.frame, 0.0f, offset);

    //Animate the container view
    [UIView animateWithDuration:0.4f delay:0.0f usingSpringWithDamping:0.7f initialSpringVelocity:0.5f options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self.containerView.frame = containerFrame;
    } completion:nil];

    //animate the cancel button
    [UIView animateWithDuration:0.4f delay:0.03f usingSpringWithDamping:0.7f initialSpringVelocity:0.5f options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self.cancelButton.frame = cancelButtonFrame;
    } completion:nil];

    //animate the dimming view
    self.backgroundColor = [UIColor clearColor];
    [UIView animateWithDuration:0.4f animations:^{
        self.backgroundColor = [UIColor colorWithWhite:0.0f alpha:self.dimmingViewAlpha];
    }];
}

- (void)dismissViewWithCompactAnimation
{
    CGFloat offset = CGRectGetHeight(self.bounds) - self.containerView.frame.origin.y;

    [UIView animateWithDuration:0.4f delay:0.0f usingSpringWithDamping:1.0f initialSpringVelocity:0.5f options:0 animations:^{
        self.containerView.frame = CGRectOffset(self.containerView.frame, 0.0f, offset);
        self.cancelButton.frame = CGRectOffset(self.cancelButton.frame, 0.0f, offset);
        self.backgroundColor = [UIColor clearColor];
    } completion:^(BOOL complete) {
        [self dismissalAnimationDidComplete];
    }];
}

- (void)presentViewWithRegularAnimation
{
    CGPoint anchorPoint = (CGPoint){0.5f, 0.5f};
    switch (self.arrowDirection) {
        case TOActionSheetArrowDirectionDown:
            anchorPoint.x = CGRectGetMidX(self.arrowImageView.frame) / CGRectGetWidth(self.containerView.bounds);
            anchorPoint.y = 1.0f;
            break;
        case TOActionSheetArrowDirectionLeft:
            anchorPoint.y = CGRectGetMidY(self.arrowImageView.frame) / CGRectGetHeight(self.containerView.bounds);
            anchorPoint.x = 0.0f;
            break;
        case TOActionSheetArrowDirectionUp:
            anchorPoint.x = CGRectGetMidX(self.arrowImageView.frame) / CGRectGetWidth(self.containerView.bounds);
            anchorPoint.y = 0.0f;
            break;
        case TOActionSheetArrowDirectionRight:
            anchorPoint.y = CGRectGetMidY(self.arrowImageView.frame) / CGRectGetHeight(self.containerView.bounds);
            anchorPoint.x = 1.0f;
            break;
        default: break;
    }

    // Changing the anchor point moves the layer, so restore the frame afterwards
    CGRect frame = self.containerView.frame;
    self.containerView.layer.anchorPoint = anchorPoint;
    self.containerView.frame = frame;

    // (A non-zero scale keeps the transform invertible, which hit-testing during the animation requires)
    self.containerView.transform = CGAffineTransformMakeScale(0.001f, 0.001f);

    [UIView animateWithDuration:0.4f delay:0.0f usingSpringWithDamping:0.7f initialSpringVelocity:0.5f options:UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         self.containerView.transform = CGAffineTransformIdentity;
                     } completion:nil];

    //animate the dimming view
    self.backgroundColor = [UIColor clearColor];
    [UIView animateWithDuration:0.4f animations:^{
        self.backgroundColor = [UIColor colorWithWhite:0.0f alpha:self.dimmingViewAlpha];
    }];
}

- (void)dismissViewWithRegularAnimation
{
    [UIView animateWithDuration:0.25f animations:^{
        self.containerView.alpha = 0.0f;
        self.backgroundColor = [UIColor clearColor];
    } completion:^(BOOL complete) {
        [self dismissalAnimationDidComplete];
    }];
}

#pragma mark - User Interaction -

- (void)buttonTapped:(UIButton *)sender
{
    // Ignore any further taps once the sheet is on its way out
    if (self.isDismissing) {
        return;
    }

    void (^tappedBlock)(void) = nil;
    if (sender == self.cancelButton) {
        tappedBlock = self.cancelButtonTappedBlock;
    }
    else if (sender == self.destructiveButton) {
        tappedBlock = self.destructiveBlock;
    }
    else {
        NSUInteger index = [self.buttonViews indexOfObject:sender];
        [sender viewWithTag:kTOActionSheetIconViewTag].tintColor = self.buttonTappedTextColor;
        if (index != NSNotFound) {
            tappedBlock = self.buttonBlocks[index];
        }
    }

    [self dismiss];

    if (tappedBlock) {
        tappedBlock();
    }
}

- (void)buttonTapDown:(UIButton *)sender
{
    [sender viewWithTag:kTOActionSheetIconViewTag].tintColor = self.buttonTappedTextColor;

    //Hide the separators around the button that was tapped
    NSUInteger buttonIndex = [self.buttonViews indexOfObject:sender];
    if (buttonIndex == NSNotFound) {
        return;
    }

    NSInteger firstIndex = (NSInteger)buttonIndex - 1;
    NSInteger secondIndex = (NSInteger)buttonIndex;
    if (self.headerIsVisible) {
        firstIndex++;
        secondIndex++;
    }

    NSInteger numberOfSeparators = (NSInteger)self.separatorViews.count;
    if (firstIndex >= 0 && firstIndex < numberOfSeparators) {
        self.separatorViews[firstIndex].hidden = YES;
    }

    if (secondIndex >= 0 && secondIndex < numberOfSeparators) {
        self.separatorViews[secondIndex].hidden = YES;
    }
}

- (void)buttonTapUp:(UIButton *)sender
{
    [sender viewWithTag:kTOActionSheetIconViewTag].tintColor = self.buttonTextColor;
    for (UIView *view in self.separatorViews) {
        view.hidden = NO;
    }
}

- (void)dimmingViewTapped:(UIGestureRecognizer *)recognizer
{
    CGPoint tapPoint = [recognizer locationInView:self];

    if (CGRectContainsPoint(self.containerView.frame, tapPoint)) {
        return;
    }

    [self dismiss];
}

- (BOOL)accessibilityPerformEscape
{
    [self dismiss];
    return YES;
}

#pragma mark - Button Configuration -

- (void)addButtonWithTitle:(NSString *)title icon:(UIImage *)icon tappedBlock:(void (^)(void))tappedBlock
{
    [self insertButtonWithTitle:title icon:icon atIndex:self.buttonTitles.count tappedBlock:tappedBlock];
}

- (void)addButtonWithTitle:(NSString *)title tappedBlock:(void (^)(void))tappedBlock
{
    [self insertButtonWithTitle:title icon:nil atIndex:self.buttonTitles.count tappedBlock:tappedBlock];
}

- (void)addButtonWithTitle:(NSString *)title atIndex:(NSInteger)index tappedBlock:(void (^)(void))tappedBlock
{
    [self insertButtonWithTitle:title icon:nil atIndex:index tappedBlock:tappedBlock];
}

- (void)insertButtonWithTitle:(NSString *)title icon:(nullable UIImage *)icon atIndex:(NSUInteger)index tappedBlock:(void (^)(void))tappedBlock
{
    if (title.length == 0 || tappedBlock == nil) {
        [NSException raise:NSInternalInconsistencyException format:@"TOActionSheet: Buttons must have both a block and a title."];
    }

    [self.buttonTitles insertObject:title atIndex:index];
    [self.buttonIcons insertObject:(icon ?: [NSNull null]) atIndex:index];
    [self.buttonBlocks insertObject:[tappedBlock copy] atIndex:index];
}

- (void)removeButtonAtIndex:(NSInteger)index
{
    [self.buttonTitles removeObjectAtIndex:index];
    [self.buttonIcons removeObjectAtIndex:index];
    [self.buttonBlocks removeObjectAtIndex:index];
}

- (void)addDestructiveButtonWithTitle:(NSString *)title icon:(UIImage *)icon tappedBlock:(void (^)(void))tappedBlock
{
    if (title.length == 0 || tappedBlock == nil) {
        [NSException raise:NSInternalInconsistencyException format:@"TOActionSheet: Buttons must have both a block and a title."];
    }

    self.destructiveIcon = icon;
    self.destructiveTitle = title;
    self.destructiveBlock = tappedBlock;
}

- (void)addDestructiveButtonWithTitle:(NSString *)title tappedBlock:(void (^)(void))tappedBlock
{
    [self addDestructiveButtonWithTitle:title icon:nil tappedBlock:tappedBlock];
}

- (void)removeDestructiveButton
{
    self.destructiveTitle = nil;
    self.destructiveIcon = nil;
    self.destructiveBlock = nil;
}

#pragma mark - Layout Calculation -

- (BOOL)compactLayout
{
    UITraitCollection *traitCollection = self.parentView.traitCollection ?: self.traitCollection;
    if (traitCollection.userInterfaceIdiom == UIUserInterfaceIdiomPhone) {
        return YES;
    }

    return (traitCollection.horizontalSizeClass == UIUserInterfaceSizeClassCompact);
}

- (BOOL)headerIsVisible
{
    return self.headerView != nil || self.title.length > 0;
}

- (CGRect)presentationRect
{
    if (self.targetView) {
        return [self.targetView convertRect:self.targetView.bounds toView:self];
    }

    if (self.targetButtonItem) {
        if (@available(iOS 17.0, *)) {
            CGRect frame = [self.targetButtonItem frameInView:self];
            if (!CGRectIsNull(frame) && !CGRectIsEmpty(frame)) {
                return frame;
            }
        }

        // Prior to iOS 17, there's no public API for getting a bar button item's frame
        UIView *view = nil;
        @try {
            view = [self.targetButtonItem valueForKey:@"view"];
        } @catch (NSException *exception) { }

        if ([view isKindOfClass:[UIView class]]) {
            return [view convertRect:view.bounds toView:self];
        }

        return CGRectZero;
    }

    // The rect is specified in the parent view's coordinate space
    if (self.parentView) {
        return [self.parentView convertRect:self.targetRect toView:self];
    }

    return self.targetRect;
}

- (TOActionSheetArrowDirection)bestArrowDirectionForPresentationRect:(CGRect)presentationRect
{
    //Work out the total size
    CGFloat height = CGRectGetHeight(self.containerView.bounds) + kTOActionSheetArrowHeight;
    CGFloat width = kTOActionSheetDefaultWidth + kTOActionSheetArrowHeight;

    //Go in a counter-clockwise direction
    if (CGRectGetMinY(presentationRect) - height > 0) {
        return TOActionSheetArrowDirectionDown; //Appears on top
    }
    else if (CGRectGetMinX(presentationRect) - width > 0) {
        return TOActionSheetArrowDirectionRight; //Left hand side
    }
    else if (CGRectGetMaxX(presentationRect) + width <= CGRectGetWidth(self.bounds)) {
        return TOActionSheetArrowDirectionLeft; //Right hand side
    }
    else if (CGRectGetMaxY(presentationRect) + height <= CGRectGetHeight(self.bounds)) {
        return TOActionSheetArrowDirectionUp; //Appears below
    }

    return TOActionSheetArrowDirectionNone;
}

- (CGRect)frameOfContainerViewWithArrowDirection:(TOActionSheetArrowDirection)direction presentationRect:(CGRect)presentationRect
{
    CGRect frame = self.containerView.frame;
    CGSize boundSize = self.bounds.size;

    switch (direction) {
        case TOActionSheetArrowDirectionDown:
            frame.origin.y = CGRectGetMinY(presentationRect) - (CGRectGetHeight(frame) + kTOActionSheetArrowHeight);
            frame.origin.x = CGRectGetMidX(presentationRect) - (CGRectGetWidth(frame) * 0.5f);
            break;
        case TOActionSheetArrowDirectionRight:
            frame.origin.y = CGRectGetMidY(presentationRect) - (CGRectGetHeight(frame) * 0.5f);
            frame.origin.x = CGRectGetMinX(presentationRect) - (CGRectGetWidth(frame) + kTOActionSheetArrowHeight);
            break;
        case TOActionSheetArrowDirectionUp:
            frame.origin.y = CGRectGetMaxY(presentationRect) + kTOActionSheetArrowHeight;
            frame.origin.x = CGRectGetMidX(presentationRect) - (CGRectGetWidth(frame) * 0.5f);
            break;
        case TOActionSheetArrowDirectionLeft:
            frame.origin.y = CGRectGetMidY(presentationRect) - (CGRectGetHeight(frame) * 0.5f);
            frame.origin.x = CGRectGetMaxX(presentationRect) + kTOActionSheetArrowHeight;
            break;
        default:
            // Nowhere to anchor to; center it instead
            frame.origin.x = (boundSize.width - CGRectGetWidth(frame)) * 0.5f;
            frame.origin.y = (boundSize.height - CGRectGetHeight(frame)) * 0.5f;
            break;
    }

    //make sure the frame doesn't leave the container bounds
    if (CGRectGetWidth(frame) > boundSize.width - (kTOActionSheetScreenPadding * 2.0f)) {
        // Too wide to respect the padding on both sides; center it instead
        frame.origin.x = (boundSize.width - CGRectGetWidth(frame)) * 0.5f;
    }
    else if (CGRectGetMaxX(frame) > (boundSize.width - kTOActionSheetScreenPadding)) {
        frame.origin.x = (boundSize.width - kTOActionSheetScreenPadding) - CGRectGetWidth(frame);
    }
    else if (frame.origin.x < kTOActionSheetScreenPadding) {
        frame.origin.x = kTOActionSheetScreenPadding;
    }

    if (CGRectGetMaxY(frame) > (boundSize.height - kTOActionSheetScreenPadding)) {
        frame.origin.y = (boundSize.height - kTOActionSheetScreenPadding) - CGRectGetHeight(frame);
    }

    // (Checked last so the top of the sheet stays visible when it is too tall to fit)
    if (frame.origin.y < kTOActionSheetScreenPadding) {
        frame.origin.y = kTOActionSheetScreenPadding;
    }

    return frame;
}

- (CGRect)frameOfArrowViewWithDirection:(TOActionSheetArrowDirection)direction presentationRect:(CGRect)presentationRect
{
    CGRect frame = self.arrowImageView.frame;
    CGRect containerFrame = self.containerView.frame;
    CGRect containerBounds = self.containerView.bounds;
    CGFloat offset = 0.0f;

    switch (direction) {
        case TOActionSheetArrowDirectionDown:
            frame.origin.y = CGRectGetHeight(containerBounds);

            offset = CGRectGetMidX(presentationRect) - CGRectGetMidX(containerFrame);
            frame.origin.x = (CGRectGetMidX(containerBounds) - (CGRectGetWidth(frame) * 0.5f)) + offset;
            break;
        case TOActionSheetArrowDirectionRight:
            offset = CGRectGetMidY(presentationRect) - CGRectGetMidY(containerFrame);
            frame.origin.y = (CGRectGetMidY(containerBounds) - (CGRectGetHeight(frame) * 0.5f)) + offset;
            frame.origin.x = CGRectGetWidth(containerBounds);
            break;
        case TOActionSheetArrowDirectionUp:
            frame.origin.y = -kTOActionSheetArrowHeight;

            offset = CGRectGetMidX(presentationRect) - CGRectGetMidX(containerFrame);
            frame.origin.x = (CGRectGetMidX(containerBounds) - (CGRectGetWidth(frame) * 0.5f)) + offset;
            break;
        case TOActionSheetArrowDirectionLeft:
            offset = CGRectGetMidY(presentationRect) - CGRectGetMidY(containerFrame);
            frame.origin.y = (CGRectGetMidY(containerBounds) - (CGRectGetHeight(frame) * 0.5f)) + offset;
            frame.origin.x = -kTOActionSheetArrowHeight;
            break;
        default:
            break;
    }

    //Cap the arrow so it doesn't go beyond the curved edges of the container view
    if (direction == TOActionSheetArrowDirectionDown || direction == TOActionSheetArrowDirectionUp) {
        frame.origin.x = MAX(kTOActionSheetBorderRadius, frame.origin.x);
        CGFloat maxX = (CGRectGetWidth(containerBounds) - kTOActionSheetBorderRadius) - kTOActionSheetArrowBase;
        frame.origin.x = MIN(maxX, frame.origin.x);
    }
    else if (direction == TOActionSheetArrowDirectionLeft || direction == TOActionSheetArrowDirectionRight) {
        frame.origin.y = MAX(kTOActionSheetBorderRadius, frame.origin.y);
        CGFloat maxY = (CGRectGetHeight(containerBounds) - kTOActionSheetBorderRadius) - kTOActionSheetArrowBase;
        frame.origin.y = MIN(maxY, frame.origin.y);
    }

    return frame;
}

- (UIColor *)bestColorForArrowWithDirection:(TOActionSheetArrowDirection)direction
{
    switch (direction) {
        case TOActionSheetArrowDirectionDown:
            if (self.destructiveTitle.length) {
                return self.destructiveButtonBackgroundColor;
            }

            if (self.buttonTitles.count) {
                return self.buttonBackgroundColor;
            }

            return self.headerBackgroundColor;
        case TOActionSheetArrowDirectionLeft:
        case TOActionSheetArrowDirectionRight:
            return self.buttonBackgroundColor;
        case TOActionSheetArrowDirectionUp:
            if (self.headerIsVisible) {
                return self.headerBackgroundColor;
            }

            return self.buttonBackgroundColor;
        default:
            break;
    }

    return self.buttonBackgroundColor;
}

#pragma mark - Accessors -

- (void)setStyle:(TOActionSheetStyle)style
{
    if (style == _style) {
        return;
    }

    _style = style;
    [self setColorsForStyle:_style];
}

@end
