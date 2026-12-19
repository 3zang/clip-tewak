#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString * const CilpErrorDomain;
FOUNDATION_EXPORT NSNotificationName const CilpConfigDidChangeNotification;

typedef NS_ENUM(NSInteger, CilpErrorCode) {
    CilpErrorInvalidConfiguration = 1,
    CilpErrorInvalidHeaderName = 2,
    CilpErrorInvalidResponse = 3,
    CilpErrorServer = 4,
    CilpErrorNetwork = 5,
    CilpErrorEmptyText = 6,
};

@interface CilpConfig : NSObject

@property (nonatomic, assign, readonly) BOOL cloudEnabled;
@property (nonatomic, copy, readonly) NSString *serverURLString;
@property (nonatomic, copy, readonly) NSString *headerName;
@property (nonatomic, copy, readonly) NSString *headerValue;
@property (nonatomic, assign, readonly) BOOL autoCloseAfterCopy;
@property (nonatomic, assign, readonly) BOOL showKeyboardAfterCopy;
@property (nonatomic, assign, readonly) BOOL autoPasteAfterCopy;
@property (nonatomic, assign, readonly) BOOL autoSendAfterPaste;
@property (nonatomic, assign, readonly) NSTimeInterval autoSendDelay;
@property (nonatomic, assign, readonly) BOOL darkTheme;
@property (nonatomic, copy, readonly) NSString *triggerIconName;
@property (nonatomic, assign, readonly) BOOL hideActionButtons;
@property (nonatomic, assign, readonly) CGFloat listTopSpacing;
@property (nonatomic, assign, readonly) BOOL hideListTitle;
@property (nonatomic, assign, readonly) CGFloat headerButtonSpacing;
@property (nonatomic, assign, readonly) BOOL replaceExpandButton;

+ (instancetype)sharedConfig;

+ (NSString *)normalizedServerURLString:(nullable NSString *)input;
+ (nullable NSURL *)endpointURLForServerURLString:(nullable NSString *)serverURLString
                                             path:(NSString *)path
                                            error:(NSError * _Nullable * _Nullable)error;
+ (BOOL)isValidHeaderName:(nullable NSString *)name;

- (void)saveWithCloudEnabled:(BOOL)cloudEnabled
             serverURLString:(nullable NSString *)serverURLString
                  headerName:(nullable NSString *)headerName
                 headerValue:(nullable NSString *)headerValue
         autoCloseAfterCopy:(BOOL)autoCloseAfterCopy
      showKeyboardAfterCopy:(BOOL)showKeyboardAfterCopy
        autoPasteAfterCopy:(BOOL)autoPasteAfterCopy
        autoSendAfterPaste:(BOOL)autoSendAfterPaste
             autoSendDelay:(NSTimeInterval)autoSendDelay
                   darkTheme:(BOOL)darkTheme
               triggerIconName:(nullable NSString *)triggerIconName
             hideActionButtons:(BOOL)hideActionButtons
               listTopSpacing:(CGFloat)listTopSpacing
               hideListTitle:(BOOL)hideListTitle
          headerButtonSpacing:(CGFloat)headerButtonSpacing
          replaceExpandButton:(BOOL)replaceExpandButton;

- (nullable NSURL *)endpointURLForPath:(NSString *)path
                                 error:(NSError * _Nullable * _Nullable)error;

- (BOOL)applyHeadersToRequest:(NSMutableURLRequest *)request
                        error:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
