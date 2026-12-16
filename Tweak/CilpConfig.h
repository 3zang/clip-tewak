#import <Foundation/Foundation.h>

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
@property (nonatomic, assign, readonly) BOOL darkTheme;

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
                   darkTheme:(BOOL)darkTheme;

- (nullable NSURL *)endpointURLForPath:(NSString *)path
                                 error:(NSError * _Nullable * _Nullable)error;

- (BOOL)applyHeadersToRequest:(NSMutableURLRequest *)request
                        error:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
