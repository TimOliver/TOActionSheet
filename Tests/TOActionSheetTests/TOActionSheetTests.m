//
//  TOActionSheetTests.m
//
//  Copyright 2015-2026 Timothy Oliver. All rights reserved.
//

#import <XCTest/XCTest.h>
#import <TOActionSheet/TOActionSheet.h>

// Expose some internals so layout state can be verified.
@interface TOActionSheet (Testing)
@property (nonatomic, readonly) NSMutableArray *buttonViews;
@property (nonatomic, readonly) NSMutableArray *separatorViews;
@property (nonatomic, readonly) UIButton *destructiveButton;
@property (nonatomic, readonly) UIView *containerView;
@property (nonatomic, readonly) UIImageView *arrowImageView;
+ (NSBundle *)resourceBundle;
- (void)buttonTapped:(UIButton *)sender;
@end

@interface TOActionSheetTests : XCTestCase
@property (nonatomic, strong) UIView *hostView;
@end

@implementation TOActionSheetTests

- (void)setUp
{
    [super setUp];
    self.hostView = [self regularHostViewWithFrame:CGRectMake(0, 0, 1024, 768)];
}

/// A host view forced into iPad-style regular traits, so the sheet uses its popover layout on any test device.
- (UIView *)regularHostViewWithFrame:(CGRect)frame
{
    UIView *view = [[UIView alloc] initWithFrame:frame];
    if (@available(iOS 17.0, *)) {
        view.traitOverrides.userInterfaceIdiom = UIUserInterfaceIdiomPad;
        view.traitOverrides.horizontalSizeClass = UIUserInterfaceSizeClassRegular;
        [view updateTraitsIfNeeded];
    }
    return view;
}

- (UIImage *)icon
{
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(24, 24)];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [[UIColor blackColor] setFill];
        [context fillRect:CGRectMake(0, 0, 24, 24)];
    }];
}

- (UIImageView *)iconViewInButton:(UIButton *)button
{
    for (UIView *view in button.subviews) {
        // Icons are the only 24x24 image views; button backgrounds are larger resizable images.
        if ([view isKindOfClass:[UIImageView class]] && CGSizeEqualToSize(((UIImageView *)view).image.size, CGSizeMake(24, 24))) {
            return (UIImageView *)view;
        }
    }
    return nil;
}

#pragma mark - Icons

- (void)testIconOnlyOnLaterButtonDoesNotCrash
{
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    [sheet addButtonWithTitle:@"First" tappedBlock:^{}];
    XCTAssertNoThrow([sheet addButtonWithTitle:@"Second" icon:[self icon] tappedBlock:^{}]);
    XCTAssertNoThrow([sheet showFromRect:CGRectMake(500, 600, 44, 44) inView:self.hostView]);

    XCTAssertEqual(sheet.buttonViews.count, 2);
    XCTAssertNil([self iconViewInButton:sheet.buttonViews[0]]);
    XCTAssertNotNil([self iconViewInButton:sheet.buttonViews[1]]);
}

- (void)testIconsStayAlignedWithTheirButtons
{
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    [sheet addButtonWithTitle:@"A" icon:[self icon] tappedBlock:^{}];
    [sheet addButtonWithTitle:@"B" icon:nil tappedBlock:^{}];
    [sheet addButtonWithTitle:@"C" icon:[self icon] tappedBlock:^{}];
    [sheet addButtonWithTitle:@"Inserted" atIndex:0 tappedBlock:^{}];
    [sheet removeButtonAtIndex:2]; // removes "B"
    [sheet showFromRect:CGRectMake(500, 600, 44, 44) inView:self.hostView];

    XCTAssertEqual(sheet.buttonViews.count, 3);
    XCTAssertEqualObjects([sheet.buttonViews[0] currentTitle], @"Inserted");
    XCTAssertNil([self iconViewInButton:sheet.buttonViews[0]]);
    XCTAssertNotNil([self iconViewInButton:sheet.buttonViews[1]]);
    XCTAssertNotNil([self iconViewInButton:sheet.buttonViews[2]]);
}

- (void)testDestructiveButtonWithIconDoesNotCrash
{
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    XCTAssertNoThrow([sheet addDestructiveButtonWithTitle:@"Delete" icon:[self icon] tappedBlock:^{}]);
    [sheet showFromRect:CGRectMake(500, 600, 44, 44) inView:self.hostView];
    XCTAssertNotNil([self iconViewInButton:sheet.destructiveButton]);
}

#pragma mark - Layout

- (void)testHeaderAndDestructiveButtonWithoutRegularButtons
{
    TOActionSheet *sheet = [[TOActionSheet alloc] initWithTitle:@"Are you sure?"];
    [sheet addDestructiveButtonWithTitle:@"Delete" tappedBlock:^{}];
    [sheet showFromRect:CGRectMake(500, 600, 44, 44) inView:self.hostView];
    XCTAssertEqual(sheet.separatorViews.count, 0);
}

- (void)testSingleButtonWithDestructiveButtonHasBackground
{
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    [sheet addButtonWithTitle:@"Only" tappedBlock:^{}];
    [sheet addDestructiveButtonWithTitle:@"Delete" tappedBlock:^{}];
    [sheet showFromRect:CGRectMake(500, 600, 44, 44) inView:self.hostView];

    UIButton *button = sheet.buttonViews.firstObject;
    XCTAssertNotNil([button backgroundImageForState:UIControlStateNormal]);
    XCTAssertNotNil([button backgroundImageForState:UIControlStateHighlighted]);
}

- (void)testRightContentStyleAlignsRight
{
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    sheet.contentstyle = TOActionSheetContentStyleRight;
    [sheet addButtonWithTitle:@"Button" tappedBlock:^{}];
    [sheet addDestructiveButtonWithTitle:@"Delete" tappedBlock:^{}];
    [sheet showFromRect:CGRectMake(500, 600, 44, 44) inView:self.hostView];

    XCTAssertEqual([sheet.buttonViews.firstObject contentHorizontalAlignment], UIControlContentHorizontalAlignmentRight);
    XCTAssertEqual(sheet.destructiveButton.contentHorizontalAlignment, UIControlContentHorizontalAlignmentRight);
}

- (void)testArrowHiddenWhenNoDirectionFits
{
    // A target spanning the whole top edge of a short host: there's no room on any side for a tall sheet.
    UIView *host = [self regularHostViewWithFrame:CGRectMake(0, 0, 320, 400)];
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    for (NSInteger i = 0; i < 8; i++) {
        [sheet addButtonWithTitle:[NSString stringWithFormat:@"Button %ld", (long)i] tappedBlock:^{}];
    }
    [sheet showFromRect:CGRectMake(0, 0, 320, 44) inView:host];

    XCTAssertTrue(sheet.arrowImageView == nil || sheet.arrowImageView.hidden);
    // With nowhere to anchor, the sheet should still be kept on screen
    XCTAssertGreaterThanOrEqual(CGRectGetMinY(sheet.containerView.frame), 0.0);
}

- (void)testArrowPointsUpWhenSheetFitsBelow
{
    UIView *host = [self regularHostViewWithFrame:CGRectMake(0, 0, 320, 600)];
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    [sheet addButtonWithTitle:@"One" tappedBlock:^{}];
    [sheet addButtonWithTitle:@"Two" tappedBlock:^{}];
    [sheet showFromRect:CGRectMake(0, 0, 320, 44) inView:host];

    XCTAssertFalse(sheet.arrowImageView.hidden);
    XCTAssertLessThan(CGRectGetMinY(sheet.arrowImageView.frame), 0.0); // Arrow sits above the container
    // The pop-up animation's anchor point change must not shift the sheet away from its target
    XCTAssertEqualWithAccuracy(CGRectGetMinY(sheet.containerView.frame), 44.0 + 13.0, 0.5);
    XCTAssertEqualWithAccuracy(CGRectGetMinX(sheet.containerView.frame), 10.0, 0.5);
}

- (void)testCompactLayoutOnPhone
{
    UIView *host = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 390, 844)];
    if (@available(iOS 17.0, *)) {
        host.traitOverrides.userInterfaceIdiom = UIUserInterfaceIdiomPhone;
        host.traitOverrides.horizontalSizeClass = UIUserInterfaceSizeClassCompact;
        [host updateTraitsIfNeeded];
    }
    TOActionSheet *sheet = [[TOActionSheet alloc] initWithTitle:@"Title"];
    [sheet addButtonWithTitle:@"One" tappedBlock:^{}];
    [sheet showFromRect:CGRectMake(0, 0, 44, 44) inView:host];

    XCTAssertTrue(sheet.arrowImageView == nil || sheet.arrowImageView.hidden);
    XCTAssertEqualWithAccuracy(CGRectGetMidX(sheet.containerView.frame), 195.0, 0.5);
}

#pragma mark - Interaction

- (void)testButtonBlockOnlyFiresOnce
{
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    __block NSInteger count = 0;
    [sheet addButtonWithTitle:@"Tap" tappedBlock:^{ count++; }];
    [sheet showFromRect:CGRectMake(500, 600, 44, 44) inView:self.hostView];

    // (Package tests run without a UIApplication, so control actions can't be dispatched; call the handler directly)
    UIButton *button = sheet.buttonViews.firstObject;
    [sheet buttonTapped:button];
    [sheet buttonTapped:button];
    XCTAssertEqual(count, 1);
}

- (void)testSheetIsAccessibilityModal
{
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    [sheet addButtonWithTitle:@"Tap" tappedBlock:^{}];
    [sheet showFromRect:CGRectMake(500, 600, 44, 44) inView:self.hostView];
    XCTAssertTrue(sheet.accessibilityViewIsModal);
}

#pragma mark - Localization

- (void)testLocalizationsAreBundled
{
    NSBundle *bundle = [TOActionSheet resourceBundle];
    XCTAssertNotNil(bundle);

    NSString *path = [bundle pathForResource:@"TOActionSheetLocalizable" ofType:@"strings" inDirectory:nil forLocalization:@"de"];
    XCTAssertNotNil(path);
    NSDictionary *strings = [NSDictionary dictionaryWithContentsOfFile:path];
    XCTAssertEqualObjects(strings[@"Cancel"], @"Abbrechen");

    path = [bundle pathForResource:@"TOActionSheetLocalizable" ofType:@"strings" inDirectory:nil forLocalization:@"it"];
    strings = [NSDictionary dictionaryWithContentsOfFile:path];
    XCTAssertEqualObjects(strings[@"Cancel"], @"Annulla");
}

- (void)testDefaultCancelTitleIsLocalized
{
    TOActionSheet *sheet = [[TOActionSheet alloc] init];
    XCTAssertEqualObjects(sheet.cancelButtonTitle, @"Cancel");
}

@end
