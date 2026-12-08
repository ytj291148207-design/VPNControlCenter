#import "BCVAppearanceSettingsController.h"
#import "BCVAppearance.h"
#import "BCVTheme.h"
#import <math.h>

static float BCVSnappedScale(float value, float maximum) {
    return fminf(maximum, fmaxf(0.50f, roundf(value * 20.0f) / 20.0f));
}

static NSString *BCVPercent(float value) {
    return [NSString stringWithFormat:@"%ld%%", (long)lroundf(value * 100.0f)];
}

static UILabel *BCVLabel(UIFontTextStyle style, UIColor *color) {
    UILabel *label = [[UILabel alloc] init];
    label.font = [UIFont preferredFontForTextStyle:style];
    label.adjustsFontForContentSizeCategory = YES;
    label.textColor = color;
    label.highlightedTextColor = color;
    label.numberOfLines = 0;
    return label;
}

static void BCVInstallStack(UITableViewCell *cell, UIStackView *stack) {
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    cell.contentView.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(10, 16, 10, 16);
    [cell.contentView addSubview:stack];
    UILayoutGuide *margins = cell.contentView.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:margins.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:margins.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:margins.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:margins.bottomAnchor]
    ]];
}

// Keep dynamic semantic UIColors, never cached resolved colors / CGColors. Some
// Preferences hosts have a legacy white UITableViewCell UIAppearance default.
// Own every state instead of relying on that proxy or UIKit's default cell fill.
@interface BCVAppearanceCell : UITableViewCell
- (void)bcv_applyTheme;
@end

@implementation BCVAppearanceCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    self = [super initWithStyle:style reuseIdentifier:identifier];
    if (self) {
        self.automaticallyUpdatesBackgroundConfiguration = NO;
        self.automaticallyUpdatesContentConfiguration = NO;
        [self bcv_applyTheme];
    }
    return self;
}
- (void)bcv_applyTheme {
    UIColor *fill = (self.selected || self.highlighted)
        ? UIColor.tertiarySystemGroupedBackgroundColor : UIColor.secondarySystemGroupedBackgroundColor;
    UIBackgroundConfiguration *background = [UIBackgroundConfiguration listGroupedCellConfiguration];
    background.backgroundColor = fill;
    background.backgroundColorTransformer = nil;
    background.visualEffect = nil;
    self.backgroundConfiguration = background;
    self.backgroundColor = fill;
    self.contentView.backgroundColor = fill;
    self.tintColor = UIColor.systemBlueColor;
}
- (void)updateConfigurationUsingState:(UICellConfigurationState *)state {
    [super updateConfigurationUsingState:state];
    [self bcv_applyTheme];
}
- (void)setSelected:(BOOL)selected animated:(BOOL)animated {
    [super setSelected:selected animated:animated];
    [self bcv_applyTheme];
}
- (void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {
    [super setHighlighted:highlighted animated:animated];
    [self bcv_applyTheme];
}
- (void)prepareForReuse {
    [super prepareForReuse];
    [self bcv_applyTheme];
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self bcv_applyTheme];
}
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self bcv_applyTheme];
}
@end

@interface BCVAppearanceSectionView : UITableViewHeaderFooterView
@property (nonatomic, strong) UILabel *caption;
- (void)bcv_applyTheme;
@end

@implementation BCVAppearanceSectionView
- (instancetype)initWithReuseIdentifier:(NSString *)identifier {
    self = [super initWithReuseIdentifier:identifier];
    if (!self) return nil;
    self.automaticallyUpdatesBackgroundConfiguration = NO;
    _caption = BCVLabel(UIFontTextStyleFootnote, UIColor.secondaryLabelColor);
    _caption.translatesAutoresizingMaskIntoConstraints = NO;
    self.contentView.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(7, 16, 7, 16);
    [self.contentView addSubview:_caption];
    UILayoutGuide *margins = self.contentView.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_caption.leadingAnchor constraintEqualToAnchor:margins.leadingAnchor],
        [_caption.trailingAnchor constraintEqualToAnchor:margins.trailingAnchor],
        [_caption.topAnchor constraintEqualToAnchor:margins.topAnchor],
        [_caption.bottomAnchor constraintEqualToAnchor:margins.bottomAnchor]
    ]];
    [self bcv_applyTheme];
    return self;
}
- (void)bcv_applyTheme {
    UIBackgroundConfiguration *background = [UIBackgroundConfiguration clearConfiguration];
    background.backgroundColor = UIColor.systemGroupedBackgroundColor;
    self.backgroundConfiguration = background;
    self.contentView.backgroundColor = UIColor.systemGroupedBackgroundColor;
    self.caption.textColor = UIColor.secondaryLabelColor;
}
- (void)prepareForReuse { [super prepareForReuse]; [self bcv_applyTheme]; }
- (void)didMoveToWindow { [super didMoveToWindow]; [self bcv_applyTheme]; }
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self bcv_applyTheme];
}
@end

// UISlider's stock VoiceOver step depends on its range; make every input use 5%.
@interface BCVAppearanceSlider : UISlider
@property (nonatomic, copy) NSString *preferenceKey;
@end

@implementation BCVAppearanceSlider
- (void)bcv_accessibilityStep:(float)step {
    self.value = BCVSnappedScale(self.value + step, self.maximumValue);
    [self sendActionsForControlEvents:UIControlEventValueChanged];
    [self sendActionsForControlEvents:UIControlEventEditingDidEnd];
}
- (void)accessibilityIncrement { [self bcv_accessibilityStep:0.05f]; }
- (void)accessibilityDecrement { [self bcv_accessibilityStep:-0.05f]; }
@end

@interface BCVAppearanceSliderCell : BCVAppearanceCell
@property (nonatomic, strong) UIStackView *headingLine;
@property (nonatomic, strong) UILabel *heading;
@property (nonatomic, strong) UILabel *percentage;
@property (nonatomic, strong) UILabel *range;
@property (nonatomic, strong) BCVAppearanceSlider *slider;
- (void)updatePercentage;
@end

@implementation BCVAppearanceSliderCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    self = [super initWithStyle:style reuseIdentifier:identifier];
    if (!self) return nil;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    _heading = BCVLabel(UIFontTextStyleBody, UIColor.labelColor);
    _percentage = BCVLabel(UIFontTextStyleHeadline, UIColor.systemBlueColor);
    _percentage.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleHeadline]
        scaledFontForFont:[UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightSemibold]];
    [_percentage setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    _range = BCVLabel(UIFontTextStyleFootnote, UIColor.secondaryLabelColor);
    _slider = [[BCVAppearanceSlider alloc] init];
    _slider.minimumValue = 0.50f;
    _slider.tintColor = UIColor.systemBlueColor;
    _slider.accessibilityHint = @"以 5% 为一步调整。完成调整后保存。";
    [_slider.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    _headingLine = [[UIStackView alloc] initWithArrangedSubviews:@[_heading, _percentage]];
    _headingLine.spacing = 12;
    _headingLine.alignment = UIStackViewAlignmentFirstBaseline;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[_headingLine, _slider, _range]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 4;
    BCVInstallStack(self, stack);
    _heading.isAccessibilityElement = NO;
    _percentage.isAccessibilityElement = NO;
    _range.isAccessibilityElement = NO;
    self.isAccessibilityElement = NO;
    self.accessibilityElements = @[_slider];
    [self bcv_updateHeadingLayout];
    return self;
}
- (void)bcv_applyTheme {
    [super bcv_applyTheme];
    self.heading.textColor = UIColor.labelColor;
    self.heading.highlightedTextColor = UIColor.labelColor;
    self.percentage.textColor = UIColor.systemBlueColor;
    self.percentage.highlightedTextColor = UIColor.systemBlueColor;
    self.range.textColor = UIColor.secondaryLabelColor;
    self.range.highlightedTextColor = UIColor.secondaryLabelColor;
    self.slider.minimumTrackTintColor = UIColor.systemBlueColor;
    self.slider.maximumTrackTintColor = UIColor.tertiarySystemFillColor;
    [self bcv_updateHeadingLayout];
}
- (void)bcv_updateHeadingLayout {
    BOOL vertical = UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory)
        || (CGRectGetWidth(self.contentView.bounds) > 0 && CGRectGetWidth(self.contentView.bounds) < 280);
    self.headingLine.axis = vertical ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
    self.headingLine.alignment = vertical ? UIStackViewAlignmentLeading : UIStackViewAlignmentFirstBaseline;
    self.headingLine.spacing = vertical ? 2 : 12;
}
- (void)layoutSubviews {
    [self bcv_updateHeadingLayout];
    [super layoutSubviews];
}
- (void)updatePercentage {
    self.percentage.text = BCVPercent(self.slider.value);
    self.slider.accessibilityValue = self.percentage.text;
}
@end

// A checkerboard makes even fully transparent and white colors understandable.
@interface BCVAppearanceSwatch : UIView
@property (nonatomic, strong) UIColor *color;
@end

@implementation BCVAppearanceSwatch
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.isAccessibilityElement = NO;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}
- (void)setColor:(UIColor *)color { _color = color; [self setNeedsDisplay]; }
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSaveGState(context);
    UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, 0.5, 0.5) cornerRadius:8];
    [shape addClip];
    for (NSInteger y = 0; y < (NSInteger)ceil(CGRectGetHeight(self.bounds) / 4); y++) {
        for (NSInteger x = 0; x < (NSInteger)ceil(CGRectGetWidth(self.bounds) / 4); x++) {
            [[UIColor colorWithWhite:((x + y) % 2 ? 0.78 : 1.0) alpha:1] setFill];
            UIRectFill(CGRectMake(x * 4, y * 4, 4, 4));
        }
    }
    [self.color setFill];
    UIRectFillUsingBlendMode(self.bounds, kCGBlendModeNormal);
    CGContextRestoreGState(context);
    [UIColor.separatorColor setStroke];
    shape.lineWidth = 1;
    [shape stroke];
}
@end

@interface BCVAppearanceColorCell : BCVAppearanceCell
@property (nonatomic, strong) UILabel *heading;
@property (nonatomic, strong) UILabel *encodedValue;
@property (nonatomic, strong) BCVAppearanceSwatch *swatch;
@end

@implementation BCVAppearanceColorCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    self = [super initWithStyle:style reuseIdentifier:identifier];
    if (!self) return nil;
    self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    self.accessibilityTraits = UIAccessibilityTraitButton;
    self.isAccessibilityElement = YES;
    _heading = BCVLabel(UIFontTextStyleBody, UIColor.labelColor);
    _encodedValue = BCVLabel(UIFontTextStyleFootnote, UIColor.secondaryLabelColor);
    _encodedValue.numberOfLines = 1;
    _encodedValue.lineBreakMode = NSLineBreakByTruncatingTail;
    UIStackView *text = [[UIStackView alloc] initWithArrangedSubviews:@[_heading, _encodedValue]];
    text.axis = UILayoutConstraintAxisVertical;
    text.spacing = 2;
    _swatch = [[BCVAppearanceSwatch alloc] initWithFrame:CGRectZero];
    [_swatch.widthAnchor constraintEqualToConstant:28].active = YES;
    [_swatch.heightAnchor constraintEqualToConstant:28].active = YES;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[text, _swatch]];
    stack.spacing = 12;
    stack.alignment = UIStackViewAlignmentCenter;
    BCVInstallStack(self, stack);
    return self;
}
- (void)bcv_applyTheme {
    [super bcv_applyTheme];
    self.heading.textColor = UIColor.labelColor;
    self.heading.highlightedTextColor = UIColor.labelColor;
    self.encodedValue.textColor = UIColor.secondaryLabelColor;
    self.encodedValue.highlightedTextColor = UIColor.secondaryLabelColor;
    [self.swatch setNeedsDisplay];
}
@end

// Do not expose inherited PSListController table delegate callbacks to UIKit.
// They expect private specifier-backed cells; forward only our own callbacks.
@interface BCVAppearanceTableAdapter : NSObject <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, weak) BCVAppearanceSettingsController *owner;
@end

@implementation BCVAppearanceTableAdapter
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return [self.owner numberOfSectionsInTableView:tableView];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [self.owner tableView:tableView numberOfRowsInSection:section];
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    return [self.owner tableView:tableView cellForRowAtIndexPath:path];
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return [self.owner tableView:tableView titleForHeaderInSection:section];
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return [self.owner tableView:tableView titleForFooterInSection:section];
}
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    BCVAppearanceSectionView *view = [tableView dequeueReusableHeaderFooterViewWithIdentifier:@"section"];
    view.caption.text = [self.owner tableView:tableView titleForHeaderInSection:section];
    view.caption.accessibilityTraits = UIAccessibilityTraitHeader;
    [view bcv_applyTheme];
    return view;
}
- (UIView *)tableView:(UITableView *)tableView viewForFooterInSection:(NSInteger)section {
    BCVAppearanceSectionView *view = [tableView dequeueReusableHeaderFooterViewWithIdentifier:@"section"];
    view.caption.text = [self.owner tableView:tableView titleForFooterInSection:section];
    view.caption.accessibilityTraits = UIAccessibilityTraitStaticText;
    [view bcv_applyTheme];
    return view;
}
- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)path {
    if ([cell isKindOfClass:BCVAppearanceCell.class]) [(BCVAppearanceCell *)cell bcv_applyTheme];
}
- (BOOL)tableView:(UITableView *)tableView shouldHighlightRowAtIndexPath:(NSIndexPath *)path {
    return path.section == 4 || path.row != 0;
}
- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)path {
    return [self.owner tableView:tableView willSelectRowAtIndexPath:path];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [self.owner tableView:tableView didSelectRowAtIndexPath:path];
}
@end

@interface BCVAppearanceSettingsController () <UIColorPickerViewControllerDelegate, UIAdaptivePresentationControllerDelegate>
@property (nonatomic, strong) UITableView *appearanceTableView;
@property (nonatomic, strong) BCVAppearanceTableAdapter *appearanceTableAdapter;
@property (nonatomic, copy) NSDictionary<NSString *, id> *appearanceValues;
@property (nonatomic, weak) BCVAppearanceSlider *activeSlider;
@property (nonatomic) BOOL refreshScheduled;
@property (nonatomic, strong) UIColorPickerViewController *activeColorPicker;
@property (nonatomic, copy) NSString *colorKey;
@property (nonatomic) BOOL colorChanged;
@property (nonatomic) BOOL writeFailurePending;
@end

@implementation BCVAppearanceSettingsController

- (void)loadView {
    // Own the UIKit table. Never touch Preferences.framework's _table/_specifiers.
    self.appearanceValues = BCVAppearanceValues();
    UITableView *table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.appearanceTableView = table;
    self.appearanceTableAdapter = [[BCVAppearanceTableAdapter alloc] init];
    self.appearanceTableAdapter.owner = self;
    table.delegate = self.appearanceTableAdapter;
    table.dataSource = self.appearanceTableAdapter;
    table.backgroundColor = UIColor.systemGroupedBackgroundColor;
    table.separatorColor = UIColor.separatorColor;
    table.tintColor = UIColor.systemBlueColor;
    table.rowHeight = UITableViewAutomaticDimension;
    table.estimatedRowHeight = 72;
    table.sectionHeaderHeight = UITableViewAutomaticDimension;
    table.estimatedSectionHeaderHeight = 30;
    table.sectionHeaderTopPadding = 0;
    table.sectionFooterHeight = UITableViewAutomaticDimension;
    table.estimatedSectionFooterHeight = 42;
    table.tableHeaderView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1, 8)];
    table.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 1, 8)];
    table.tableHeaderView.backgroundColor = UIColor.systemGroupedBackgroundColor;
    table.tableFooterView.backgroundColor = UIColor.systemGroupedBackgroundColor;
    [table registerClass:BCVAppearanceSliderCell.class forCellReuseIdentifier:@"scale"];
    [table registerClass:BCVAppearanceColorCell.class forCellReuseIdentifier:@"color"];
    [table registerClass:BCVAppearanceCell.class forCellReuseIdentifier:@"action"];
    [table registerClass:BCVAppearanceSectionView.class forHeaderFooterViewReuseIdentifier:@"section"];
    self.view = table;
    [self bcv_connectOwnTable];
}

- (void)bcv_connectOwnTable {
    // Some Preferences versions reconfigure the table during their lifecycle.
    self.appearanceTableView.delegate = self.appearanceTableAdapter;
    self.appearanceTableView.dataSource = self.appearanceTableAdapter;
    [self bcv_applyTableTheme];
}

- (void)bcv_applyTableTheme {
    UITableView *table = self.appearanceTableView;
    table.backgroundView = nil;
    table.backgroundColor = UIColor.systemGroupedBackgroundColor;
    table.separatorColor = UIColor.separatorColor;
    table.tintColor = UIColor.systemBlueColor;
    table.tableHeaderView.backgroundColor = UIColor.systemGroupedBackgroundColor;
    table.tableFooterView.backgroundColor = UIColor.systemGroupedBackgroundColor;
    for (UITableViewCell *cell in table.visibleCells) {
        if ([cell isKindOfClass:BCVAppearanceCell.class]) [(BCVAppearanceCell *)cell bcv_applyTheme];
    }
    for (NSInteger section = 0; section < table.numberOfSections; section++) {
        BCVAppearanceSectionView *header = (BCVAppearanceSectionView *)[table headerViewForSection:section];
        BCVAppearanceSectionView *footer = (BCVAppearanceSectionView *)[table footerViewForSection:section];
        if ([header isKindOfClass:BCVAppearanceSectionView.class]) [header bcv_applyTheme];
        if ([footer isKindOfClass:BCVAppearanceSectionView.class]) [footer bcv_applyTheme];
    }
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (!self.isViewLoaded) return;
    [self bcv_applyTableTheme];
    // Dynamic Type also updates row heights; do not interrupt an active drag.
    if (![previousTraitCollection.preferredContentSizeCategory isEqualToString:self.traitCollection.preferredContentSizeCategory]) {
        [self bcv_scheduleRefresh];
    }
}

// Public aliases accommodate PSListController lifecycle calls without private ivars.
- (UITableView *)table {
    if (!self.appearanceTableView) [self loadViewIfNeeded];
    return self.appearanceTableView;
}
- (UITableView *)tableView {
    if (!self.appearanceTableView) [self loadViewIfNeeded];
    return self.appearanceTableView;
}
- (NSMutableArray *)specifiers { return [NSMutableArray array]; }
- (void)reloadSpecifiers { [self bcv_scheduleRefresh]; }

- (void)viewDidLoad {
    [super viewDidLoad];
    [self bcv_connectOwnTable];
    self.title = @"VPN 外观";
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(bcv_appearanceChanged:)
                   name:BCVAppearanceDidChangeNotification object:nil];
    [center addObserver:self selector:@selector(bcv_becameActive:)
                   name:UIApplicationDidBecomeActiveNotification object:nil];
    [center addObserver:self selector:@selector(bcv_willResignActive:)
                   name:UIApplicationWillResignActiveNotification object:nil];
    [center addObserver:self selector:@selector(bcv_appearanceChanged:)
                   name:UIContentSizeCategoryDidChangeNotification object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self bcv_connectOwnTable];
    // Re-read the shared domain, including changes made while Settings was away.
    BCVAppearanceReload();
    [self bcv_scheduleRefresh];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self bcv_connectOwnTable];
    [self bcv_showPendingWriteFailure];
}

- (void)viewWillDisappear:(BOOL)animated {
    // A navigation/app interruption can end a drag without a normal touch-up.
    if (self.activeSlider) [self bcv_sliderEnded:self.activeSlider];
    [super viewWillDisappear:animated];
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    _appearanceTableView.delegate = nil;
    _appearanceTableView.dataSource = nil;
    _activeColorPicker.delegate = nil;
    _activeColorPicker.presentationController.delegate = nil;
}

- (void)bcv_becameActive:(NSNotification *)notification {
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        [weakSelf bcv_connectOwnTable];
        BCVAppearanceReload();
        [weakSelf bcv_scheduleRefresh];
        [weakSelf bcv_showPendingWriteFailure];
    });
}

- (void)bcv_willResignActive:(NSNotification *)notification {
    if (self.activeSlider) [self bcv_sliderEnded:self.activeSlider];
}

- (void)bcv_appearanceChanged:(NSNotification *)notification {
    // The appearance layer already reloaded when delivering this notification.
    [self bcv_scheduleRefresh];
}

- (BOOL)bcv_isTracking {
    if (self.activeSlider) return YES;
    for (UITableViewCell *cell in self.appearanceTableView.visibleCells) {
        if ([cell isKindOfClass:BCVAppearanceSliderCell.class] &&
            ((BCVAppearanceSliderCell *)cell).slider.isTracking) return YES;
    }
    return NO;
}

- (void)bcv_scheduleRefresh {
    if (!NSThread.isMainThread) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf bcv_scheduleRefresh]; });
        return;
    }
    if (self.refreshScheduled) return;
    self.refreshScheduled = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        typeof(self) self = weakSelf;
        if (!self) return;
        self.refreshScheduled = NO;
        if (!self.isViewLoaded || [self bcv_isTracking]) return;
        self.appearanceValues = BCVAppearanceValues();
        [self.appearanceTableView reloadData];
    });
    // If tracking deferred this refresh, the touch-end/cancel handler retries it.
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 5; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section < 2 ? 3 : 2;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"矢量地球 · 默认图标";
        case 1: return @"透明 PNG · 可选素材";
        case 2: return @"彗星";
        case 3: return @"成功涟漪";
        default: return @"帮助与重置";
    }
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"未加载有效 PNG 时显示矢量地球。两种图标设置独立，颜色依据真实连接状态。";
        case 1: return @"仅在加载有效透明 PNG 时生效。安装说明见下方；本页不会切换图标模式。";
        case 2: return @"每步 5%，松手后保存。默认保留多层配色，色块仅作高光参考。";
        case 3: return @"仅调整成功涟漪的大小与颜色；不改变时长，仍遵循“减少动态效果”。";
        default: return @"重置全部 10 项：4 项大小与 6 项颜色。不删除素材，不连接或断开 VPN。";
    }
}

- (NSString *)bcv_keyForIndexPath:(NSIndexPath *)path {
    if (path.section == 0) {
        if (path.row == 0) return BCVVectorSizeKey;
        return path.row == 1 ? BCVVectorOnColorKey : BCVVectorOffColorKey;
    }
    if (path.section == 1) {
        if (path.row == 0) return BCVGlyphSizeKey;
        return path.row == 1 ? BCVGlyphOnColorKey : BCVGlyphOffColorKey;
    }
    if (path.section == 2) return path.row == 0 ? BCVCometSizeKey : BCVCometColorKey;
    if (path.section == 3) return path.row == 0 ? BCVRippleSizeKey : BCVRippleColorKey;
    return nil;
}

- (NSString *)bcv_titleForColorKey:(NSString *)key {
    if ([key isEqualToString:BCVGlyphOnColorKey] || [key isEqualToString:BCVVectorOnColorKey]) return @"已连接颜色";
    if ([key isEqualToString:BCVGlyphOffColorKey] || [key isEqualToString:BCVVectorOffColorKey]) return @"未连接颜色";
    return [key isEqualToString:BCVCometColorKey] ? @"彗星颜色" : @"涟漪颜色";
}

- (UIColor *)bcv_defaultColorForKey:(NSString *)key {
    if ([key isEqualToString:BCVGlyphOnColorKey] || [key isEqualToString:BCVVectorOnColorKey]) return [UIColor colorWithRed:0.04 green:0.40 blue:0.98 alpha:1];
    if ([key isEqualToString:BCVGlyphOffColorKey] || [key isEqualToString:BCVVectorOffColorKey]) return [UIColor colorWithWhite:1 alpha:0.95];
    return BCVAccentBrightColor();
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == 4) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"action" forIndexPath:path];
        BOOL reset = path.row == 1;
        UIColor *tint = reset ? UIColor.systemRedColor : UIColor.systemBlueColor;
        UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
        content.text = reset ? @"恢复默认外观…" : @"PNG 安装与使用说明";
        content.textProperties.color = tint;
        content.textProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        content.textProperties.adjustsFontForContentSizeCategory = YES;
        content.textProperties.numberOfLines = 0;
        content.image = [UIImage systemImageNamed:reset ? @"arrow.counterclockwise" : @"info.circle"];
        content.imageProperties.tintColor = tint;
        cell.contentConfiguration = content;
        cell.accessoryType = reset ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
        cell.accessibilityTraits = UIAccessibilityTraitButton;
        cell.accessibilityHint = reset ? @"需要确认。不会删除素材或更改连接状态。" : @"查看素材路径、透明度和加载规则。";
        [(BCVAppearanceCell *)cell bcv_applyTheme];
        return cell;
    }
    NSString *key = [self bcv_keyForIndexPath:path];
    if (path.row == 0) {
        BCVAppearanceSliderCell *cell = [tableView dequeueReusableCellWithIdentifier:@"scale" forIndexPath:path];
        NSArray<NSString *> *titles = @[@"地球大小", @"PNG 主体大小", @"彗星大小", @"涟漪大小"];
        cell.heading.text = titles[path.section];
        cell.slider.preferenceKey = key;
        cell.slider.maximumValue = path.section < 2 ? 1.50f : 2.00f;
        cell.slider.value = [self.appearanceValues[key] floatValue];
        cell.slider.accessibilityLabel = cell.heading.text;
        cell.range.text = [NSString stringWithFormat:@"50%% – %@ · 默认 100%%", BCVPercent(cell.slider.maximumValue)];
        [cell updatePercentage];
        [cell.slider removeTarget:self action:NULL forControlEvents:UIControlEventAllEvents];
        [cell.slider addTarget:self action:@selector(bcv_sliderBegan:) forControlEvents:UIControlEventTouchDown];
        [cell.slider addTarget:self action:@selector(bcv_sliderChanged:) forControlEvents:UIControlEventValueChanged];
        [cell.slider addTarget:self action:@selector(bcv_sliderEnded:)
              forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventEditingDidEnd];
        return cell;
    }
    BCVAppearanceColorCell *cell = [tableView dequeueReusableCellWithIdentifier:@"color" forIndexPath:path];
    NSString *encoded = self.appearanceValues[key];
    BOOL isDefault = [encoded isEqualToString:@"default"];
    UIColor *color = BCVAppearanceColor(encoded, [self bcv_defaultColorForKey:key]);
    cell.heading.text = [self bcv_titleForColorKey:key];
    cell.encodedValue.text = isDefault
        ? [NSString stringWithFormat:@"默认 · %@", BCVAppearanceHexFromColor(color)] : encoded;
    cell.swatch.color = color;
    cell.accessibilityLabel = cell.heading.text;
    cell.accessibilityValue = cell.encodedValue.text;
    cell.accessibilityHint = @"选择颜色、透明度，或单独恢复默认颜色。";
    return cell;
}

- (void)bcv_sliderBegan:(BCVAppearanceSlider *)slider { self.activeSlider = slider; }

- (void)bcv_sliderChanged:(BCVAppearanceSlider *)slider {
    slider.value = BCVSnappedScale(slider.value, slider.maximumValue);
    for (UITableViewCell *cell in self.appearanceTableView.visibleCells) {
        if ([cell isKindOfClass:BCVAppearanceSliderCell.class] &&
            ((BCVAppearanceSliderCell *)cell).slider == slider) {
            [(BCVAppearanceSliderCell *)cell updatePercentage];
            break;
        }
    }
    // Deliberately no disk write or notification during a drag.
}

- (void)bcv_sliderEnded:(BCVAppearanceSlider *)slider {
    [self bcv_sliderChanged:slider];
    self.activeSlider = nil;
    [self bcv_commitValue:@(slider.value) forKey:slider.preferenceKey];
    [self bcv_scheduleRefresh];
}

- (void)bcv_commitValue:(id)value forKey:(NSString *)key {
    if (![BCVAppearanceValues()[key] isEqual:value] && !BCVAppearanceSetValue(key, value)) {
        [self bcv_recordWriteFailure];
    }
    [self bcv_scheduleRefresh];
}

- (void)bcv_recordWriteFailure {
    // Rollback is best-effort. Display current CFPreferences values, not verified disk contents.
    BCVAppearanceReload();
    self.writeFailurePending = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf bcv_showPendingWriteFailure];
    });
}

- (void)bcv_showPendingWriteFailure {
    if (!self.writeFailurePending || !self.isViewLoaded || !self.view.window) return;
    UIViewController *presented = self.presentedViewController;
    if (presented) {
        if (presented.isBeingDismissed && presented.transitionCoordinator) {
            __weak typeof(self) weakSelf = self;
            [presented.transitionCoordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
                (void)context;
                [weakSelf bcv_showPendingWriteFailure];
            }];
        }
        return;
    }
    self.writeFailurePending = NO;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"未能保存外观设置"
        message:@"保存失败，已尝试恢复原值，但无法确认设置是否已写入磁盘。页面显示的是当前可用值，不代表已成功保存。请确认偏好目录可写后重试；无需切换 VPN。"
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)path {
    return path.row == 0 && path.section != 4 ? nil : path;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (path.section == 4) {
        if (path.row == 0) [self bcv_showPNGHelp];
        else [self bcv_confirmReset];
        return;
    }
    if (path.row == 0 || self.presentedViewController) return;
    NSString *key = [self bcv_keyForIndexPath:path];
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:[self bcv_titleForColorKey:key]
        message:@"支持透明度。完成或关闭颜色面板后保存；“默认”保留模块原有配色。"
        preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [menu addAction:[UIAlertAction actionWithTitle:@"选择颜色…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        [weakSelf dismissViewControllerAnimated:YES completion:^{ [weakSelf bcv_presentColorPickerForKey:key]; }];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"使用默认颜色" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        [weakSelf dismissViewControllerAnimated:YES completion:^{ [weakSelf bcv_commitValue:@"default" forKey:key]; }];
    }]];
    [menu addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    // Required for action sheets in iPad / narrow multitasking presentations.
    UIPopoverPresentationController *popover = menu.popoverPresentationController;
    popover.sourceView = tableView;
    popover.sourceRect = [tableView rectForRowAtIndexPath:path];
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)bcv_presentColorPickerForKey:(NSString *)key {
    if (self.presentedViewController || !self.view.window) return;
    UIColorPickerViewController *picker = [[UIColorPickerViewController alloc] init];
    picker.title = [self bcv_titleForColorKey:key];
    picker.supportsAlpha = YES;
    picker.selectedColor = BCVAppearanceColor(BCVAppearanceValues()[key], [self bcv_defaultColorForKey:key]);
    picker.modalPresentationStyle = UIModalPresentationPageSheet;
    self.colorKey = key;
    self.colorChanged = NO;
    self.activeColorPicker = picker;
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
    picker.presentationController.delegate = self;
}

- (void)colorPickerViewController:(UIColorPickerViewController *)viewController
                  didSelectColor:(UIColor *)color continuously:(BOOL)continuously {
    if (viewController == self.activeColorPicker) self.colorChanged = YES;
    // Staged by UIKit. Save once on close, not for every spectrum/alpha update.
}

- (void)bcv_finishColorPicker:(UIColorPickerViewController *)picker {
    if (picker != self.activeColorPicker) return;
    NSString *key = self.colorKey;
    BOOL changed = self.colorChanged;
    NSString *encoded = BCVAppearanceHexFromColor(picker.selectedColor);
    picker.delegate = nil;
    self.activeColorPicker = nil;
    self.colorKey = nil;
    self.colorChanged = NO;
    if (changed && key) [self bcv_commitValue:encoded forKey:key];
    else [self bcv_scheduleRefresh];
}

- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)viewController {
    // UIKit dismisses its close-button presentation automatically.
    [self bcv_finishColorPicker:viewController];
}

- (void)presentationControllerDidDismiss:(UIPresentationController *)presentationController {
    if (presentationController.presentedViewController == self.activeColorPicker) {
        [self bcv_finishColorPicker:self.activeColorPicker];
    }
    [self bcv_showPendingWriteFailure];
}

- (void)bcv_showPNGHelp {
    if (self.presentedViewController) return;
    NSString *path = @"/var/mobile/Library/Preferences/com.brkr1.tweaks.betterccvpn/CustomGlyph.png";
    NSString *message = [NSString stringWithFormat:@"未加载有效 PNG 时使用默认矢量地球；有效 PNG 会优先显示，无需在本页切换。两者大小与已连接 / 未连接颜色独立。\n\nPNG 只使用透明轮廓，忽略原图 RGB。放入：\n%@\n\n路径映射不同时，以模块生成的 README-CustomGlyph.txt 为准；也可随 bundle 安装。替换后关闭再打开控制中心。\n\n本页不导入或删除素材，不执行 VPN 操作。", path];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"PNG 安装与使用说明"
        message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"复制参考路径" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        (void)action;
        UIPasteboard.generalPasteboard.string = path;
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)bcv_confirmReset {
    if (self.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"恢复默认外观？"
        message:@"恢复全部 10 项外观设置：地球、PNG 主体、彗星与涟漪的 4 项大小恢复 100%，6 项颜色恢复默认。不会删除素材，也不会连接或断开 VPN。"
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"恢复默认" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        (void)action;
        [weakSelf dismissViewControllerAnimated:YES completion:^{
            typeof(self) self = weakSelf;
            if (!self) return;
            if (!BCVAppearanceReset()) [self bcv_recordWriteFailure];
            [self bcv_scheduleRefresh];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
@end
