#import <UIKit/UIKit.h>
#import <ControlCenterUIKit/CCUIButtonModuleViewController.h>

NS_ASSUME_NONNULL_BEGIN

@interface BCVContentViewController : CCUIButtonModuleViewController <CCUIContentModuleContentViewController>
@property (nonatomic, readonly) CGFloat preferredExpandedContentHeight;
@property (nonatomic, readonly) CGFloat preferredExpandedContentWidth;
@property (nonatomic, readonly) BOOL providesOwnPlatter;
- (void)refreshCollapsedAppearance;
@end

NS_ASSUME_NONNULL_END
