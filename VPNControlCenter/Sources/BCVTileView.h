#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 收起磁贴及展开头部均可复用。默认以 CAShapeLayer 绘制；
// 可选 CustomGlyph.png 以 alpha 轮廓替换地球主体，未连接白色、已连接蓝色；
// 外圈、彗星与涟漪保持矢量动画。
@interface BCVTileView : UIView

@property (nonatomic, assign, readonly, getter=isConnected) BOOL connected;
@property (nonatomic, assign, readonly, getter=isBusy) BOOL busy;

- (void)setConnected:(BOOL)connected animated:(BOOL)animated;
- (void)setBusy:(BOOL)busy targetingOn:(BOOL)targetOn;
- (void)finishBusyWithConnected:(BOOL)connected success:(BOOL)success;

// 控制中心收起时停掉持续动画，重新出现时恢复。
- (void)setMotionEnabled:(BOOL)enabled;

// 主线程调用。优先 /var/mobile/Library（兼容 /private/var/mobile），再尝试宿主用户 Library。
// 首次/元数据变化时按需创建用户目录及路径说明/状态文本，不生成 PNG、不弹窗。
// 仅普通静态 PNG，<=4 MiB、每边 <=2048 px；缺失/无效尝试后备，最后回退矢量。
// 初始化、进入 window、setMotionEnabled:YES 检查；不在布局/动画帧中读盘或反复解码。
- (void)reloadCustomGlyphIfNeeded;

- (void)playFailure;

// 原生按钮接管触摸后，转发按压状态以保留主体/轨道的按压回弹。
- (void)setPressed:(BOOL)pressed;

@end

NS_ASSUME_NONNULL_END
