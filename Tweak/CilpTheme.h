#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface CilpTheme : NSObject

+ (UIColor *)backgroundForDarkTheme:(BOOL)darkTheme;
+ (UIColor *)surfaceForDarkTheme:(BOOL)darkTheme;
+ (UIColor *)fieldBackgroundForDarkTheme:(BOOL)darkTheme;
+ (UIColor *)primaryTextForDarkTheme:(BOOL)darkTheme;
+ (UIColor *)secondaryTextForDarkTheme:(BOOL)darkTheme;
+ (UIColor *)separatorForDarkTheme:(BOOL)darkTheme;
+ (UIColor *)accentForDarkTheme:(BOOL)darkTheme;
+ (UIColor *)destructiveColor;

+ (void)applyToViewController:(UIViewController *)viewController darkTheme:(BOOL)darkTheme;
+ (void)applyNavigationAppearanceToNavigationController:(nullable UINavigationController *)navigationController
                                             darkTheme:(BOOL)darkTheme;

@end

NS_ASSUME_NONNULL_END
