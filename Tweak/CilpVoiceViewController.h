#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 语音合成菜单页：fish.audio 配置、音色选择、上传克隆、测试合成。
@interface CilpVoiceViewController : UIViewController
/// 长按插件入口时直接弹出选择音色列表。
+ (void)presentVoicePickerFromViewController:(UIViewController *)presenter;
@end

NS_ASSUME_NONNULL_END
