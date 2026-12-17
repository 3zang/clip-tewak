#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^CilpListCompletion)(NSArray<NSString *> * _Nullable items, NSError * _Nullable error);
typedef void (^CilpAddCompletion)(NSInteger statusCode, NSString * _Nullable message, NSError * _Nullable error);

@interface CilpAPIClient : NSObject

+ (instancetype)sharedClient;

- (void)fetchListWithCompletion:(CilpListCompletion)completion;
- (void)fetchListForcingRefresh:(BOOL)forceRefresh
                     completion:(CilpListCompletion)completion;
- (void)addText:(NSString *)text completion:(CilpAddCompletion)completion;
- (void)deleteItemAtIndex:(NSUInteger)index
               completion:(CilpAddCompletion)completion;
- (void)invalidateListCache;

@end

NS_ASSUME_NONNULL_END
