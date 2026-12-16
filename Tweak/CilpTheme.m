#import "CilpTheme.h"

@implementation CilpTheme

// Colors follow the reference tweak's palette exactly.
+ (UIColor *)backgroundForDarkTheme:(BOOL)darkTheme {
    if (darkTheme) {
        return [UIColor colorWithRed:0.067 green:0.067 blue:0.078 alpha:1.0];
    }
    return [UIColor colorWithRed:0.949 green:0.949 blue:0.957 alpha:1.0];
}

+ (UIColor *)surfaceForDarkTheme:(BOOL)darkTheme {
    if (darkTheme) {
        return [UIColor colorWithRed:0.102 green:0.102 blue:0.125 alpha:1.0];
    }
    return [UIColor whiteColor];
}

+ (UIColor *)fieldBackgroundForDarkTheme:(BOOL)darkTheme {
    if (darkTheme) {
        return [UIColor colorWithRed:0.063 green:0.063 blue:0.078 alpha:1.0];
    }
    return [UIColor colorWithRed:0.953 green:0.953 blue:0.961 alpha:1.0];
}

+ (UIColor *)primaryTextForDarkTheme:(BOOL)darkTheme {
    return darkTheme
        ? [UIColor colorWithWhite:0.96 alpha:1.0]
        : [UIColor colorWithWhite:0.12 alpha:1.0];
}

+ (UIColor *)secondaryTextForDarkTheme:(BOOL)darkTheme {
    return darkTheme
        ? [UIColor colorWithWhite:0.58 alpha:1.0]
        : [UIColor colorWithWhite:0.55 alpha:1.0];
}

+ (UIColor *)separatorForDarkTheme:(BOOL)darkTheme {
    return [self fieldBackgroundForDarkTheme:darkTheme];
}

+ (UIColor *)accentForDarkTheme:(BOOL)darkTheme {
    return [self primaryTextForDarkTheme:darkTheme];
}

+ (UIColor *)destructiveColor {
    return [UIColor systemRedColor];
}

+ (void)applyToViewController:(UIViewController *)viewController darkTheme:(BOOL)darkTheme {
    if (!viewController) return;

    viewController.overrideUserInterfaceStyle = darkTheme
        ? UIUserInterfaceStyleDark
        : UIUserInterfaceStyleLight;
    viewController.view.backgroundColor = [self backgroundForDarkTheme:darkTheme];
    [self applyNavigationAppearanceToNavigationController:viewController.navigationController darkTheme:darkTheme];
}

+ (void)applyNavigationAppearanceToNavigationController:(UINavigationController *)navigationController
                                             darkTheme:(BOOL)darkTheme {
    if (!navigationController) return;

    navigationController.overrideUserInterfaceStyle = darkTheme
        ? UIUserInterfaceStyleDark
        : UIUserInterfaceStyleLight;
    navigationController.view.backgroundColor = [self backgroundForDarkTheme:darkTheme];

    UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
    [appearance configureWithOpaqueBackground];
    appearance.backgroundColor = [self backgroundForDarkTheme:darkTheme];
    appearance.shadowColor = [self separatorForDarkTheme:darkTheme];
    appearance.titleTextAttributes = @{
        NSForegroundColorAttributeName: [self primaryTextForDarkTheme:darkTheme]
    };
    appearance.largeTitleTextAttributes = @{
        NSForegroundColorAttributeName: [self primaryTextForDarkTheme:darkTheme]
    };

    UINavigationBar *bar = navigationController.navigationBar;
    bar.standardAppearance = appearance;
    bar.scrollEdgeAppearance = appearance;
    bar.compactAppearance = appearance;
    bar.tintColor = [self primaryTextForDarkTheme:darkTheme];
    bar.barStyle = darkTheme ? UIBarStyleBlack : UIBarStyleDefault;
    bar.translucent = NO;
}

@end
