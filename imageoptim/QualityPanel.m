//
//  QualityPanel.m
//

#import "QualityPanel.h"
#import "ImageOptimController.h"

static NSString *const kHideQualityPanel = @"HideQualityPanel";
static NSString *const kQualityPanelWidened = @"QualityPanelWidened";
static const CGFloat kPanelWidth = 260;

@implementation QualityPanel

static QualityPanel *sharedPanel;
static NSView *panelView;
static NSLayoutConstraint *sideWidth;

#pragma mark - Factories

+ (NSUserDefaultsController *)defs {
    return [NSUserDefaultsController sharedUserDefaultsController];
}

+ (void)bindEnabledToLossy:(NSControl *)c {
    [c bind:NSEnabledBinding toObject:[self defs] withKeyPath:@"values.LossyEnabled" options:nil];
}

+ (NSTextField *)label:(NSString *)text font:(NSFont *)font color:(NSColor *)color {
    NSTextField *l = [NSTextField labelWithString:text];
    l.font = font;
    if (color) l.textColor = color;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

+ (NSSlider *)sliderForKey:(NSString *)key min:(double)min max:(double)max ticks:(NSInteger)ticks {
    NSSlider *s = [NSSlider sliderWithValue:min minValue:min maxValue:max target:nil action:nil];
    s.numberOfTickMarks = ticks;
    s.continuous = YES;
    s.translatesAutoresizingMaskIntoConstraints = NO;
    [s bind:NSValueBinding toObject:[self defs] withKeyPath:[@"values." stringByAppendingString:key] options:nil];
    [self bindEnabledToLossy:s];
    return s;
}

+ (NSTextField *)valueLabelForKey:(NSString *)key font:(NSFont *)font {
    NSTextField *l = [self label:@"" font:font color:nil];
    NSNumberFormatter *f = [NSNumberFormatter new];
    f.numberStyle = NSNumberFormatterDecimalStyle;
    f.maximumFractionDigits = 0;
    f.roundingMode = NSNumberFormatterRoundCeiling; // matches the Preferences window
    f.positiveSuffix = @"%";
    l.formatter = f;
    l.alignment = NSTextAlignmentRight;
    [l bind:NSValueBinding toObject:[self defs] withKeyPath:[@"values." stringByAppendingString:key] options:nil];
    [self bindEnabledToLossy:l];
    return l;
}

#pragma mark - Main window panel

+ (NSView *)sliderSection:(NSString *)title key:(NSString *)key min:(double)min max:(double)max ticks:(NSInteger)ticks {
    NSTextField *titleLabel = [self label:title font:[NSFont systemFontOfSize:12 weight:NSFontWeightMedium] color:nil];
    [self bindEnabledToLossy:titleLabel];
    NSTextField *value = [self valueLabelForKey:key font:[NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightRegular]];
    NSStackView *header = [NSStackView stackViewWithViews:@[titleLabel, value]];
    header.distribution = NSStackViewDistributionEqualSpacing;

    NSSlider *slider = [self sliderForKey:key min:min max:max ticks:ticks];
    NSStackView *section = [NSStackView stackViewWithViews:@[header, slider]];
    section.orientation = NSUserInterfaceLayoutOrientationVertical;
    section.alignment = NSLayoutAttributeLeading;
    section.spacing = 2;
    [header.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;
    [slider.widthAnchor constraintEqualToAnchor:section.widthAnchor].active = YES;
    return section;
}

+ (NSView *)buildPanelWithPrefsTarget:(id)prefsTarget {
    NSVisualEffectView *bg = [NSVisualEffectView new];
    bg.material = NSVisualEffectMaterialSidebar;
    bg.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    bg.translatesAutoresizingMaskIntoConstraints = NO;

    NSTextField *heading = [self label:NSLocalizedString(@"Quality", @"side panel heading")
                                  font:[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold] color:nil];

    NSButton *lossy = [NSButton checkboxWithTitle:NSLocalizedString(@"Enable lossy minification", @"") target:nil action:nil];
    [lossy bind:NSValueBinding toObject:[self defs] withKeyPath:@"values.LossyEnabled" options:nil];
    NSTextField *caption = [self label:NSLocalizedString(@"Makes files much smaller, but may change how images look", @"")
                                  font:[NSFont systemFontOfSize:11] color:[NSColor secondaryLabelColor]];
    caption.lineBreakMode = NSLineBreakByWordWrapping;
    caption.maximumNumberOfLines = 0;
    caption.preferredMaxLayoutWidth = kPanelWidth - 32;

    NSView *jpeg = [self sliderSection:NSLocalizedString(@"JPEG quality", @"") key:@"JpegOptimMaxQuality" min:50 max:99 ticks:26];
    NSView *png = [self sliderSection:NSLocalizedString(@"PNG quality", @"") key:@"PngMinQuality" min:40 max:100 ticks:7];
    NSView *gif = [self sliderSection:NSLocalizedString(@"GIF quality", @"") key:@"GifQuality" min:40 max:100 ticks:7];

    NSButton *more = [NSButton buttonWithTitle:NSLocalizedString(@"More Settings…", @"side panel button") target:prefsTarget action:@selector(showPrefs:)];
    more.controlSize = NSControlSizeSmall;
    more.font = [NSFont systemFontOfSize:[NSFont smallSystemFontSize]];

    NSStackView *stack = [NSStackView stackViewWithViews:@[heading, lossy, caption, jpeg, png, gif, more]];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 14;
    [stack setCustomSpacing:6 afterView:heading];
    [stack setCustomSpacing:2 afterView:lossy];
    [stack setCustomSpacing:18 afterView:caption];
    [stack setCustomSpacing:20 afterView:gif];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    for (NSView *v in @[jpeg, png, gif, caption]) {
        [v.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;
    }

    [bg addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:bg.topAnchor constant:16],
        [stack.leadingAnchor constraintEqualToAnchor:bg.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:bg.trailingAnchor constant:-16],
        [stack.bottomAnchor constraintLessThanOrEqualToAnchor:bg.bottomAnchor constant:-16],
        [bg.widthAnchor constraintEqualToConstant:kPanelWidth],
    ]];
    return bg;
}

+ (void)installInWindow:(NSWindow *)window prefsTarget:(id)prefsTarget {
    if (!window || panelView) return;
    sharedPanel = [QualityPanel new];

    NSView *oldContent = window.contentView;
    NSRect frame = window.frame;

    NSView *panel = [self buildPanelWithPrefsTarget:prefsTarget];
    NSBox *separator = [NSBox new];
    separator.boxType = NSBoxSeparator;
    separator.translatesAutoresizingMaskIntoConstraints = NO;

    // Separator + panel live in one container whose width collapses when hidden
    NSView *side = [NSView new];
    side.translatesAutoresizingMaskIntoConstraints = NO;
    [side addSubview:separator];
    [side addSubview:panel];
    panelView = side;

    NSView *root = [NSView new];
    window.contentView = root;
    oldContent.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:oldContent];
    [root addSubview:side];

    sideWidth = [side.widthAnchor constraintEqualToConstant:kPanelWidth + 1];
    [NSLayoutConstraint activateConstraints:@[
        [oldContent.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],
        [oldContent.topAnchor constraintEqualToAnchor:root.topAnchor],
        [oldContent.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
        [oldContent.trailingAnchor constraintEqualToAnchor:side.leadingAnchor],
        [side.topAnchor constraintEqualToAnchor:root.topAnchor],
        [side.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
        [side.trailingAnchor constraintEqualToAnchor:root.trailingAnchor],
        sideWidth,
        [separator.leadingAnchor constraintEqualToAnchor:side.leadingAnchor],
        [separator.topAnchor constraintEqualToAnchor:side.topAnchor],
        [separator.bottomAnchor constraintEqualToAnchor:side.bottomAnchor],
        [separator.widthAnchor constraintEqualToConstant:1],
        [panel.leadingAnchor constraintEqualToAnchor:separator.trailingAnchor],
        [panel.topAnchor constraintEqualToAnchor:side.topAnchor],
        [panel.bottomAnchor constraintEqualToAnchor:side.bottomAnchor],
    ]];
    [self applyHidden];
    [[NSUserDefaults standardUserDefaults] addObserver:sharedPanel forKeyPath:kHideQualityPanel options:0 context:NULL];

    // First time only: make room for the panel instead of squeezing the file list
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    if (![ud boolForKey:kQualityPanelWidened]) {
        [ud setBool:YES forKey:kQualityPanelWidened];
        frame.size.width += kPanelWidth;
    }
    [window setFrame:frame display:YES];

    NSMenu *windowMenu = NSApp.windowsMenu;
    if (windowMenu) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:NSLocalizedString(@"Hide Quality Panel", @"")
                                                      action:@selector(toggleQualityPanel:) keyEquivalent:@"p"];
        item.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
        item.target = sharedPanel;
        [windowMenu insertItem:[NSMenuItem separatorItem] atIndex:0];
        [windowMenu insertItem:item atIndex:0];
    }
}

+ (void)applyHidden {
    BOOL hidden = [[NSUserDefaults standardUserDefaults] boolForKey:kHideQualityPanel];
    panelView.hidden = hidden;
    sideWidth.constant = hidden ? 0 : kPanelWidth + 1;
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    [QualityPanel applyHidden];
}

- (IBAction)toggleQualityPanel:(id)sender {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setBool:![ud boolForKey:kHideQualityPanel] forKey:kHideQualityPanel];
}

- (BOOL)validateMenuItem:(NSMenuItem *)item {
    if (item.action == @selector(toggleQualityPanel:)) {
        BOOL hidden = [[NSUserDefaults standardUserDefaults] boolForKey:kHideQualityPanel];
        item.title = hidden ? NSLocalizedString(@"Show Quality Panel", @"") : NSLocalizedString(@"Hide Quality Panel", @"");
    }
    return YES;
}

@end
