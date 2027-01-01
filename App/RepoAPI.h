#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface XPPRepoAPI : NSObject
@property(nonatomic, copy, readonly) NSString *owner;
@property(nonatomic, copy, readonly) NSString *repository;
@property(nonatomic, copy, readonly) NSString *branch;
+ (instancetype)shared;
- (BOOL)saveToken:(NSString *)token error:(NSError * _Nullable * _Nullable)error;
- (nullable NSString *)token;
- (void)requestPath:(NSString *)path method:(NSString *)method body:(nullable NSDictionary *)body completion:(void (^)(id _Nullable result, NSError * _Nullable error))completion;
- (void)uploadData:(NSData *)data toPath:(NSString *)path message:(NSString *)message completion:(void (^)(NSError * _Nullable error))completion;
- (void)uploadBatchItems:(NSArray<NSDictionary *> *)items message:(NSString *)message completion:(void (^)(NSArray<NSDictionary *> *results, NSError * _Nullable commitError))completion;
- (void)listDirectory:(NSString *)path completion:(void (^)(NSArray<NSDictionary *> * _Nullable items, NSError * _Nullable error))completion;
- (void)fetchTextFile:(NSString *)path completion:(void (^)(NSString * _Nullable content, NSString * _Nullable sha, NSError * _Nullable error))completion;
- (void)deleteFile:(NSString *)path sha:(NSString *)sha message:(NSString *)message completion:(void (^)(NSError * _Nullable error))completion;
- (void)moveFile:(NSString *)path toPath:(NSString *)destinationPath sha:(NSString *)sha message:(NSString *)message completion:(void (^)(NSError * _Nullable error))completion;
- (void)replaceData:(NSData *)data toPath:(NSString *)path sha:(NSString *)sha message:(NSString *)message completion:(void (^)(NSError * _Nullable error))completion;
- (void)fetchFileData:(NSString *)path completion:(void (^)(NSData * _Nullable data, NSString * _Nullable sha, NSError * _Nullable error))completion;
- (void)saveText:(NSString *)text toPath:(NSString *)path sha:(nullable NSString *)sha message:(NSString *)message completion:(void (^)(NSError * _Nullable error))completion;
- (void)latestWorkflowStatus:(void (^)(NSDictionary * _Nullable run, NSError * _Nullable error))completion;
@end
NS_ASSUME_NONNULL_END