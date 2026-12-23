#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 二级菜单页共用基类（卡片/开关行/字段/加减行/主题/自动保存）。
@interface CilpSubSettingsBaseViewController : UIViewController
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;
- (UIView *)cardWithRows:(NSArray<UIView *> *)rows;
- (UIView *)switchRowWithTitle:(NSString *)title toggle:(UISwitch *)toggle;
- (UIView *)fieldGroupWithTitle:(NSString *)title field:(UITextField *)field;
- (UITextField *)makeFieldWithPlaceholder:(NSString *)placeholder;
- (UIView *)stepperRowWithTitle:(NSString *)title
                    minusButton:(UIButton *)minusButton
                     valueLabel:(UILabel *)valueLabel
                     plusButton:(UIButton *)plusButton;
- (UIButton *)stepperButtonWithIcon:(NSString *)icon action:(SEL)action;
- (UILabel *)hintLabelWithText:(NSString *)text;
- (void)applyTheme;
- (void)saveSilently;
@end

/// 二级菜单：云端配置（启用云端 + 服务器地址 + Header 参数）。
@interface CilpCloudSettingsViewController : CilpSubSettingsBaseViewController
@end

/// 二级菜单：布局设置（入口图标 / 列表顶部间距 / 入口图标间距）。
@interface CilpLayoutSettingsViewController : CilpSubSettingsBaseViewController
@end

NS_ASSUME_NONNULL_END
