#import "RepoAPI.h"
#import <Security/Security.h>

static NSString * const XPTokenService = @"com.oliixwxiilo.chouxiangpai.github";
static NSString * const XPOwner = @"oliixwxiilo";
static NSString * const XPRepo = @"oliixwxiilo.github.io";
static NSString * const XPBranch = @"main";

@interface XPPRepoAPI ()
@property(nonatomic, copy, readwrite) NSString *owner;
@property(nonatomic, copy, readwrite) NSString *repository;
@property(nonatomic, copy, readwrite) NSString *branch;
@end

@implementation XPPRepoAPI
+ (instancetype)shared { static XPPRepoAPI *x; static dispatch_once_t once; dispatch_once(&once, ^{ x=[XPPRepoAPI new]; }); return x; }
- (instancetype)init { if ((self=[super init])) { _owner=XPOwner; _repository=XPRepo; _branch=XPBranch; } return self; }
- (void)saveToken:(NSString *)token {
    NSData *data=[token dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *q=@{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,(__bridge id)kSecAttrService:XPTokenService,(__bridge id)kSecAttrAccount:@"github-token"};
    SecItemDelete((__bridge CFDictionaryRef)q);
    if (data.length) { NSMutableDictionary *a=[q mutableCopy]; a[(__bridge id)kSecValueData]=data; a[(__bridge id)kSecAttrAccessible]=(__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly; SecItemAdd((__bridge CFDictionaryRef)a,NULL); }
}
- (NSString *)token {
    NSDictionary *q=@{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,(__bridge id)kSecAttrService:XPTokenService,(__bridge id)kSecAttrAccount:@"github-token",(__bridge id)kSecReturnData:@YES,(__bridge id)kSecMatchLimit:(__bridge id)kSecMatchLimitOne};
    CFTypeRef result=NULL; if (SecItemCopyMatching((__bridge CFDictionaryRef)q,&result)!=errSecSuccess) return nil;
    NSData *d=CFBridgingRelease(result); return [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
}
- (NSString *)encodedPath:(NSString *)path {
    NSMutableCharacterSet *allowed=[NSCharacterSet.URLPathAllowedCharacterSet mutableCopy];
    [allowed removeCharactersInString:@"/?#"];
    NSMutableArray *parts=[NSMutableArray array];
    for (NSString *part in [path componentsSeparatedByString:@"/"]) [parts addObject:[part stringByAddingPercentEncodingWithAllowedCharacters:allowed] ?: part];
    return [parts componentsJoinedByString:@"/"];
}
- (void)requestPath:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(void (^)(id,NSError *))completion {
    NSString *token=[self token];
    if (!token.length) { dispatch_async(dispatch_get_main_queue(),^{ completion(nil,[NSError errorWithDomain:@"AbstractPai" code:401 userInfo:@{NSLocalizedDescriptionKey:@"请先配置 GitHub Token。"}]); }); return; }
    NSURL *url=[NSURL URLWithString:[NSString stringWithFormat:@"https://api.github.com/repos/%@/%@%@",self.owner,self.repository,path]];
    NSMutableURLRequest *req=[NSMutableURLRequest requestWithURL:url]; req.HTTPMethod=method;
    [req setValue:[NSString stringWithFormat:@"Bearer %@",token] forHTTPHeaderField:@"Authorization"];
    [req setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
    [req setValue:@"2022-11-28" forHTTPHeaderField:@"X-GitHub-Api-Version"];
    if (body) { req.HTTPBody=[NSJSONSerialization dataWithJSONObject:body options:0 error:nil]; [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"]; }
    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
        if (error) { dispatch_async(dispatch_get_main_queue(),^{ completion(nil,error); }); return; }
        NSHTTPURLResponse *http=(id)response; id json=data.length?[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:nil]:@{};
        if (http.statusCode<200 || http.statusCode>=300) {
            NSString *msg=[json isKindOfClass:NSDictionary.class]?json[@"message"]:nil;
            NSError *e=[NSError errorWithDomain:@"AbstractPai" code:http.statusCode userInfo:@{NSLocalizedDescriptionKey:msg?:[NSString stringWithFormat:@"GitHub API 请求失败（HTTP %ld）",(long)http.statusCode]}];
            dispatch_async(dispatch_get_main_queue(),^{ completion(nil,e); }); return;
        }
        dispatch_async(dispatch_get_main_queue(),^{ completion(json,nil); });
    }] resume];
}
- (void)uploadNewData:(NSData *)data toPath:(NSString *)path message:(NSString *)message completion:(void (^)(NSError *))completion {
    if (!data.length) { completion([NSError errorWithDomain:@"AbstractPai" code:400 userInfo:@{NSLocalizedDescriptionKey:@"文件内容为空。"}]); return; }
    NSString *encoded=[self encodedPath:path];
    // Refuse existing paths. This protects published packages and icons from accidental replacement.
    [self requestPath:[NSString stringWithFormat:@"/contents/%@?ref=%@",encoded,self.branch] method:@"GET" body:nil completion:^(id existing,NSError *lookupError){
        if (!lookupError) { completion([NSError errorWithDomain:@"AbstractPai" code:409 userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithFormat:@"目标文件已存在：%@。为避免误覆盖，本次上传已取消。请先在 GitHub 手动处理旧文件。",path]}]); return; }
        if (lookupError.code!=404) { completion(lookupError); return; }
        NSString *blob=[data base64EncodedStringWithOptions:0];
        [self requestPath:[NSString stringWithFormat:@"/git/ref/heads/%@",self.branch] method:@"GET" body:nil completion:^(id ref,NSError *e){
            if(e){completion(e);return;} NSString *head=ref[@"object"][@"sha"];
            [self requestPath:[NSString stringWithFormat:@"/git/commits/%@",head] method:@"GET" body:nil completion:^(id commit,NSError *e2){
                if(e2){completion(e2);return;} NSString *baseTree=commit[@"tree"][@"sha"];
                [self requestPath:@"/git/blobs" method:@"POST" body:@{@"content":blob,@"encoding":@"base64"} completion:^(id blobResult,NSError *e3){
                    if(e3){completion(e3);return;}
                    NSDictionary *entry=@{@"path":path,@"mode":@"100644",@"type":@"blob",@"sha":blobResult[@"sha"]};
                    [self requestPath:@"/git/trees" method:@"POST" body:@{@"base_tree":baseTree,@"tree":@[entry]} completion:^(id tree,NSError *e4){
                        if(e4){completion(e4);return;}
                        [self requestPath:@"/git/commits" method:@"POST" body:@{@"message":message,@"tree":tree[@"sha"],@"parents":@[head]} completion:^(id newCommit,NSError *e5){
                            if(e5){completion(e5);return;}
                            [self requestPath:[NSString stringWithFormat:@"/git/refs/heads/%@",self.branch] method:@"PATCH" body:@{@"sha":newCommit[@"sha"],@"force":@NO} completion:^(id updated,NSError *e6){ completion(e6); }];
                        }];
                    }];
                }];
            }];
        }];
    }];
}
- (void)uploadData:(NSData *)data toPath:(NSString *)path message:(NSString *)message completion:(void (^)(NSError *))completion {
    [self uploadNewData:data toPath:path message:message completion:completion];
}
- (void)listDirectory:(NSString *)path completion:(void (^)(NSArray *,NSError *))completion {
    NSString *encoded=[self encodedPath:path];
    NSString *endpoint=encoded.length?[NSString stringWithFormat:@"/contents/%@",encoded]:@"/contents";
    [self requestPath:[NSString stringWithFormat:@"%@?ref=%@",endpoint,self.branch] method:@"GET" body:nil completion:^(id result,NSError *error){
        if(error){completion(nil,error);return;} completion([result isKindOfClass:NSArray.class]?result:@[],nil);
    }];
}
- (void)fetchTextFile:(NSString *)path completion:(void (^)(NSString *,NSString *,NSError *))completion {
    [self requestPath:[NSString stringWithFormat:@"/contents/%@?ref=%@",[self encodedPath:path],self.branch] method:@"GET" body:nil completion:^(id r,NSError *e){
        if(e){completion(nil,nil,e);return;}
        NSString *encoded=r[@"content"]; NSString *clean=[[encoded componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsJoinedByString:@""];
        NSData *d=[[NSData alloc] initWithBase64EncodedString:clean options:0]; NSString *s=[[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
        if(!s){completion(nil,nil,[NSError errorWithDomain:@"AbstractPai" code:422 userInfo:@{NSLocalizedDescriptionKey:@"文件不是有效的 UTF-8 文本。"}]);return;}
        completion(s,r[@"sha"],nil);
    }];
}
- (void)saveText:(NSString *)text toPath:(NSString *)path sha:(NSString *)sha message:(NSString *)message completion:(void (^)(NSError *))completion {
    NSData *data=[text dataUsingEncoding:NSUTF8StringEncoding];
    if(!data){completion([NSError errorWithDomain:@"AbstractPai" code:400 userInfo:@{NSLocalizedDescriptionKey:@"文本编码失败。"}]);return;}
    NSMutableDictionary *body=[@{@"message":message,@"content":[data base64EncodedStringWithOptions:0],@"branch":self.branch} mutableCopy];
    if(sha.length) body[@"sha"]=sha;
    [self requestPath:[NSString stringWithFormat:@"/contents/%@",[self encodedPath:path]] method:@"PUT" body:body completion:^(id result,NSError *e){ completion(e); }];
}

- (void)deleteFile:(NSString *)path sha:(NSString *)sha message:(NSString *)message completion:(void (^)(NSError *))completion {
    if(!sha.length){completion([NSError errorWithDomain:@"AbstractPai" code:400 userInfo:@{NSLocalizedDescriptionKey:@"缺少文件 SHA，已取消删除。请刷新目录后重试。"}]);return;}
    NSDictionary *body=@{@"message":message,@"sha":sha,@"branch":self.branch};
    [self requestPath:[NSString stringWithFormat:@"/contents/%@",[self encodedPath:path]] method:@"DELETE" body:body completion:^(id result,NSError *e){completion(e);}];
}
- (void)replaceData:(NSData *)data toPath:(NSString *)path sha:(NSString *)sha message:(NSString *)message completion:(void (^)(NSError *))completion {
    if(!data.length || !sha.length){completion([NSError errorWithDomain:@"AbstractPai" code:400 userInfo:@{NSLocalizedDescriptionKey:@"文件内容为空或缺少原文件 SHA。"}]);return;}
    NSDictionary *body=@{@"message":message,@"content":[data base64EncodedStringWithOptions:0],@"sha":sha,@"branch":self.branch};
    [self requestPath:[NSString stringWithFormat:@"/contents/%@",[self encodedPath:path]] method:@"PUT" body:body completion:^(id result,NSError *e){completion(e);}];
}
- (void)fetchFileData:(NSString *)path completion:(void (^)(NSData *,NSString *,NSError *))completion {
    [self requestPath:[NSString stringWithFormat:@"/contents/%@?ref=%@",[self encodedPath:path],self.branch] method:@"GET" body:nil completion:^(id r,NSError *e){
        if(e){completion(nil,nil,e);return;}
        NSString *encoded=r[@"content"];
        if(![encoded isKindOfClass:NSString.class] || !encoded.length){completion(nil,r[@"sha"],[NSError errorWithDomain:@"AbstractPai" code:413 userInfo:@{NSLocalizedDescriptionKey:@"GitHub 未在 Contents API 返回文件内容（文件可能超过 API 内联大小限制）。"}]);return;}
        NSString *clean=[[encoded componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsJoinedByString:@""];
        NSData *data=[[NSData alloc] initWithBase64EncodedString:clean options:0];
        if(!data){completion(nil,r[@"sha"],[NSError errorWithDomain:@"AbstractPai" code:422 userInfo:@{NSLocalizedDescriptionKey:@"无法解码文件内容。"}]);return;}
        completion(data,r[@"sha"],nil);
    }];
}
- (void)latestWorkflowStatus:(void (^)(NSDictionary *,NSError *))completion {
    [self requestPath:[NSString stringWithFormat:@"/actions/runs?per_page=1&branch=%@",self.branch] method:@"GET" body:nil completion:^(id r,NSError *e){
        if(e){completion(nil,e);return;} NSArray *runs=r[@"workflow_runs"]; completion(runs.count?runs.firstObject:nil,nil);
    }];
}
@end