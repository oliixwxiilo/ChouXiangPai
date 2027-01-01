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
- (void)stageBatchItems:(NSArray<NSDictionary *> *)items index:(NSUInteger)index entries:(NSMutableArray<NSDictionary *> *)entries results:(NSMutableArray<NSDictionary *> *)results seenPaths:(NSMutableSet<NSString *> *)seenPaths message:(NSString *)message completion:(void (^)(NSArray<NSDictionary *> *,NSError *))completion;
@end

@implementation XPPRepoAPI
+ (instancetype)shared { static XPPRepoAPI *x; static dispatch_once_t once; dispatch_once(&once, ^{ x=[XPPRepoAPI new]; }); return x; }
- (instancetype)init { if ((self=[super init])) { _owner=XPOwner; _repository=XPRepo; _branch=XPBranch; } return self; }
- (BOOL)saveToken:(NSString *)token error:(NSError **)error {
    NSString *clean=[token stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
    NSDictionary *query=@{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
                          (__bridge id)kSecAttrService:XPTokenService,
                          (__bridge id)kSecAttrAccount:@"github-token"};
    OSStatus status=SecItemDelete((__bridge CFDictionaryRef)query);
    if(status!=errSecSuccess && status!=errSecItemNotFound) {
        CFStringRef message=SecCopyErrorMessageString(status,NULL);
        NSString *detail=message?CFBridgingRelease(message):@"未知错误";
        if(error)*error=[NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithFormat:@"清理旧 Token 失败（Keychain %d）：%@",(int)status,detail]}];
        return NO;
    }
    if(!clean.length) return YES;
    NSData *data=[clean dataUsingEncoding:NSUTF8StringEncoding];
    NSMutableDictionary *item=[query mutableCopy];
    item[(__bridge id)kSecValueData]=data;
    item[(__bridge id)kSecAttrAccessible]=(__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
    status=SecItemAdd((__bridge CFDictionaryRef)item,NULL);
    if(status!=errSecSuccess) {
        CFStringRef message=SecCopyErrorMessageString(status,NULL);
        NSString *detail=message?CFBridgingRelease(message):@"未知错误";
        if(error)*error=[NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithFormat:@"写入 iPhone Keychain 失败（OSStatus %d）：%@。请检查 App 签名的 Keychain 权限。",(int)status,detail]}];
        return NO;
    }
    NSString *saved=[self token];
    if(![saved isEqualToString:clean]) {
        if(error)*error=[NSError errorWithDomain:@"ChouXiangPai.Keychain" code:-1 userInfo:@{NSLocalizedDescriptionKey:@"Token 写入后无法从 Keychain 读回，保存未通过验证。"}];
        return NO;
    }
    return YES;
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
- (NSError *)apiErrorForStatus:(NSInteger)status payload:(id)payload headers:(NSDictionary *)headers {
    NSString *apiMessage=[payload isKindOfClass:NSDictionary.class] && [payload[@"message"] isKindOfClass:NSString.class] ? payload[@"message"] : nil;
    NSString *detail=apiMessage.length?apiMessage:@"GitHub 未返回详细错误信息。";
    NSArray *items=[payload isKindOfClass:NSDictionary.class] && [payload[@"errors"] isKindOfClass:NSArray.class] ? payload[@"errors"] : nil;
    if(items.count) {
        NSMutableArray *parts=[NSMutableArray array];
        for(id item in items) {
            if([item isKindOfClass:NSString.class])[parts addObject:item];
            else if([item isKindOfClass:NSDictionary.class]) {
                NSString *message=item[@"message"]?:item[@"code"]?:item[@"field"];
                if([message isKindOfClass:NSString.class])[parts addObject:message];
            }
        }
        if(parts.count)detail=[NSString stringWithFormat:@"%@（%@）",detail,[parts componentsJoinedByString:@"；"]];
    }
    NSString *advice=nil;
    switch(status) {
        case 401: advice=@"请检查 Fine-grained PAT 是否有效、是否已过期，并重新配置 Token。"; break;
        case 403: {
            NSString *remaining=headers[@"X-RateLimit-Remaining"]?:headers[@"x-ratelimit-remaining"];
            NSString *retry=headers[@"Retry-After"]?:headers[@"retry-after"];
            if([remaining isEqual:@"0"])advice=[NSString stringWithFormat:@"GitHub API 请求次数已用完。请稍后重试%@。",retry.length?[NSString stringWithFormat:@"（Retry-After: %@）",retry]:@""];
            else advice=@"当前 Token 可能缺少所需权限，或 GitHub 暂时限制了请求。请确认仓库 Contents 权限；查询 Actions 时还需要 Actions 只读权限。";
            break;
        }
        case 404: advice=@"目标仓库或文件不存在；对于私有仓库，权限不足时 GitHub 也可能返回 404。请检查仓库名称、分支和 Token 权限。"; break;
        case 409: advice=@"仓库内容已发生变化或发生并发冲突。请刷新文件列表后重新操作。"; break;
        case 422: advice=@"GitHub 无法处理本次提交，可能是路径、文件内容或请求参数不符合要求。请检查目标路径及文件状态。"; break;
        case 429: advice=@"请求过于频繁，请稍后重试。"; break;
        default: if(status>=500)advice=@"GitHub 服务暂时异常，请稍后重试，并检查 GitHub Status。"; break;
    }
    NSString *message=advice.length?[NSString stringWithFormat:@"HTTP %ld：%@\n\n建议：%@",(long)status,detail,advice]:[NSString stringWithFormat:@"HTTP %ld：%@",(long)status,detail];
    return [NSError errorWithDomain:@"AbstractPai.GitHubAPI" code:status userInfo:@{NSLocalizedDescriptionKey:message}];
}
- (void)requestPath:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(void (^)(id,NSError *))completion {
    NSString *token=[self token];
    if (!token.length) { dispatch_async(dispatch_get_main_queue(),^{ completion(nil,[NSError errorWithDomain:@"AbstractPai" code:401 userInfo:@{NSLocalizedDescriptionKey:@"尚未配置 GitHub Token。请先打开连接设置并保存 Fine-grained PAT。"}]); }); return; }
    NSString *urlString=[NSString stringWithFormat:@"https://api.github.com/repos/%@/%@%@",self.owner,self.repository,path];
    NSURL *url=[NSURL URLWithString:urlString];
    if(!url || !url.host.length) { dispatch_async(dispatch_get_main_queue(),^{completion(nil,[NSError errorWithDomain:@"AbstractPai" code:400 userInfo:@{NSLocalizedDescriptionKey:@"GitHub API 请求地址无效，请检查仓库路径。"}]);}); return; }
    NSMutableURLRequest *req=[NSMutableURLRequest requestWithURL:url]; req.HTTPMethod=method; req.timeoutInterval=45.0;
    [req setValue:[NSString stringWithFormat:@"Bearer %@",token] forHTTPHeaderField:@"Authorization"];
    [req setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
    [req setValue:@"2022-11-28" forHTTPHeaderField:@"X-GitHub-Api-Version"];
    [req setValue:@"ChouXiangPai-iOS" forHTTPHeaderField:@"User-Agent"];
    if (body) {
        NSError *encodeError=nil;
        NSData *jsonData=[NSJSONSerialization dataWithJSONObject:body options:0 error:&encodeError];
        if(!jsonData) { dispatch_async(dispatch_get_main_queue(),^{completion(nil,encodeError?:[NSError errorWithDomain:@"AbstractPai" code:400 userInfo:@{NSLocalizedDescriptionKey:@"请求数据无法编码为 JSON。"}]);}); return; }
        req.HTTPBody=jsonData; [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    }
    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
        if (error) {
            NSError *network=[NSError errorWithDomain:@"AbstractPai.Network" code:error.code userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithFormat:@"网络请求失败：%@。请检查网络连接后重试。",error.localizedDescription?:@"未知网络错误"],NSUnderlyingErrorKey:error}];
            dispatch_async(dispatch_get_main_queue(),^{completion(nil,network);}); return;
        }
        if(![response isKindOfClass:NSHTTPURLResponse.class]) {
            dispatch_async(dispatch_get_main_queue(),^{completion(nil,[NSError errorWithDomain:@"AbstractPai" code:502 userInfo:@{NSLocalizedDescriptionKey:@"未收到有效的 GitHub HTTP 响应。"}]);}); return;
        }
        NSHTTPURLResponse *http=(id)response;
        NSError *jsonError=nil;
        id json=nil;
        if(data.length) {
            json=[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:&jsonError];
            if(!json && http.statusCode>=200 && http.statusCode<300) {
                NSError *decode=[NSError errorWithDomain:@"AbstractPai.GitHubAPI" code:502 userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithFormat:@"GitHub 返回的数据无法解析为 JSON：%@",jsonError.localizedDescription?:@"未知格式错误"]}];
                dispatch_async(dispatch_get_main_queue(),^{completion(nil,decode);}); return;
            }
        }
        if (http.statusCode<200 || http.statusCode>=300) {
            NSError *apiError=[self apiErrorForStatus:http.statusCode payload:json headers:http.allHeaderFields?:@{}];
            dispatch_async(dispatch_get_main_queue(),^{ completion(nil,apiError); }); return;
        }
        dispatch_async(dispatch_get_main_queue(),^{ completion(json?:@{},nil); });
    }] resume];
}
- (void)commitTreeEntries:(NSArray<NSDictionary *> *)entries message:(NSString *)message retryCount:(NSUInteger)retryCount completion:(void (^)(NSError *))completion {
    [self requestPath:[NSString stringWithFormat:@"/git/ref/heads/%@",self.branch] method:@"GET" body:nil completion:^(id ref,NSError *refError) {
        if(refError) { completion(refError); return; }
        NSString *head=ref[@"object"][@"sha"];
        if(!head.length) { completion([NSError errorWithDomain:@"AbstractPai" code:502 userInfo:@{NSLocalizedDescriptionKey:@"无法取得最新分支版本。"}]); return; }
        [self requestPath:[NSString stringWithFormat:@"/git/commits/%@",head] method:@"GET" body:nil completion:^(id commit,NSError *commitError) {
            if(commitError) { completion(commitError); return; }
            NSString *baseTree=commit[@"tree"][@"sha"];
            if(!baseTree.length) { completion([NSError errorWithDomain:@"AbstractPai" code:502 userInfo:@{NSLocalizedDescriptionKey:@"无法取得最新 Git 树。"}]); return; }
            [self requestPath:@"/git/trees" method:@"POST" body:@{@"base_tree":baseTree,@"tree":entries} completion:^(id tree,NSError *treeError) {
                if(treeError) { completion(treeError); return; }
                NSString *treeSHA=tree[@"sha"];
                [self requestPath:@"/git/commits" method:@"POST" body:@{@"message":message,@"tree":treeSHA,@"parents":@[head]} completion:^(id newCommit,NSError *newCommitError) {
                    if(newCommitError) { completion(newCommitError); return; }
                    [self requestPath:[NSString stringWithFormat:@"/git/refs/heads/%@",self.branch] method:@"PATCH" body:@{@"sha":newCommit[@"sha"],@"force":@NO} completion:^(id updated,NSError *updateError) {
                        NSString *detail=updateError.localizedDescription.lowercaseString;
                        BOOL race=updateError.code==422 && ([detail containsString:@"not a fast forward"] || [detail containsString:@"fast-forward"]);
                        if(race && retryCount<3) {
                            [self commitTreeEntries:entries message:message retryCount:retryCount+1 completion:completion];
                            return;
                        }
                        completion(updateError);
                    }];
                }];
            }];
        }];
    }];
}
- (void)stageBatchItems:(NSArray<NSDictionary *> *)items index:(NSUInteger)index entries:(NSMutableArray<NSDictionary *> *)entries results:(NSMutableArray<NSDictionary *> *)results seenPaths:(NSMutableSet<NSString *> *)seenPaths message:(NSString *)message completion:(void (^)(NSArray<NSDictionary *> *,NSError *))completion {
    if(index>=items.count) {
        if(!entries.count) { completion(results,nil); return; }
        [self commitTreeEntries:entries message:message retryCount:0 completion:^(NSError *commitError) {
            if(commitError) {
                for(NSMutableDictionary *item in results) {
                    if([item[@"success"] boolValue]) {
                        item[@"success"]=@NO;
                        item[@"error"]=commitError.localizedDescription?:@"统一提交失败";
                    }
                }
            }
            completion(results,commitError);
        }];
        return;
    }
    NSDictionary *item=items[index];
    NSString *path=[item[@"path"] isKindOfClass:NSString.class]?item[@"path"]:@"";
    NSData *data=[item[@"data"] isKindOfClass:NSData.class]?item[@"data"]:nil;
    if(!path.length || !data.length) {
        [results addObject:[@{@"path":path.length?path:@"（路径无效）",@"success":@NO,@"error":@"文件路径无效或文件内容为空"} mutableCopy]];
        [self stageBatchItems:items index:index+1 entries:entries results:results seenPaths:seenPaths message:message completion:completion];
        return;
    }
    if([seenPaths containsObject:path]) {
        [results addObject:[@{@"path":path,@"success":@NO,@"error":@"本次选择中存在同名目标路径，重复项已跳过"} mutableCopy]];
        [self stageBatchItems:items index:index+1 entries:entries results:results seenPaths:seenPaths message:message completion:completion];
        return;
    }
    [seenPaths addObject:path];
    NSString *encoded=[self encodedPath:path];
    [self requestPath:[NSString stringWithFormat:@"/contents/%@?ref=%@",encoded,self.branch] method:@"GET" body:nil completion:^(id existing,NSError *lookupError) {
        if(!lookupError) {
            [results addObject:[@{@"path":path,@"success":@NO,@"error":@"目标文件已存在，为避免覆盖已跳过"} mutableCopy]];
            [self stageBatchItems:items index:index+1 entries:entries results:results seenPaths:seenPaths message:message completion:completion];
            return;
        }
        if(lookupError.code!=404) {
            [results addObject:[@{@"path":path,@"success":@NO,@"error":lookupError.localizedDescription?:@"检查目标路径失败"} mutableCopy]];
            [self stageBatchItems:items index:index+1 entries:entries results:results seenPaths:seenPaths message:message completion:completion];
            return;
        }
        NSString *base64=[data base64EncodedStringWithOptions:0];
        [self requestPath:@"/git/blobs" method:@"POST" body:@{@"content":base64,@"encoding":@"base64"} completion:^(id blobResult,NSError *blobError) {
            NSString *blobSHA=[blobResult[@"sha"] isKindOfClass:NSString.class]?blobResult[@"sha"]:nil;
            if(blobError || !blobSHA.length) {
                [results addObject:[@{@"path":path,@"success":@NO,@"error":blobError.localizedDescription?:@"GitHub 未返回 Blob SHA"} mutableCopy]];
            } else {
                [entries addObject:@{@"path":path,@"mode":@"100644",@"type":@"blob",@"sha":blobSHA}];
                [results addObject:[@{@"path":path,@"success":@YES} mutableCopy]];
            }
            [self stageBatchItems:items index:index+1 entries:entries results:results seenPaths:seenPaths message:message completion:completion];
        }];
    }];
}
- (void)uploadBatchItems:(NSArray<NSDictionary *> *)items message:(NSString *)message completion:(void (^)(NSArray<NSDictionary *> *,NSError *))completion {
    if(!items.count) {
        completion(@[],[NSError errorWithDomain:@"AbstractPai" code:400 userInfo:@{NSLocalizedDescriptionKey:@"没有可暂存的文件。"}]);
        return;
    }
    NSMutableArray *entries=[NSMutableArray array];
    NSMutableArray *results=[NSMutableArray array];
    NSMutableSet *seenPaths=[NSMutableSet set];
    [self stageBatchItems:items index:0 entries:entries results:results seenPaths:seenPaths message:message completion:completion];
}
- (void)uploadNewData:(NSData *)data toPath:(NSString *)path message:(NSString *)message completion:(void (^)(NSError *))completion {
    if(!data.length) { completion([NSError errorWithDomain:@"AbstractPai" code:400 userInfo:@{NSLocalizedDescriptionKey:@"文件内容为空。"}]); return; }
    NSString *encoded=[self encodedPath:path];
    [self requestPath:[NSString stringWithFormat:@"/contents/%@?ref=%@",encoded,self.branch] method:@"GET" body:nil completion:^(id existing,NSError *lookupError) {
        if(!lookupError) { completion([NSError errorWithDomain:@"AbstractPai" code:409 userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithFormat:@"目标文件已存在：%@。为避免误覆盖，本次上传已取消。",path]}]); return; }
        if(lookupError.code!=404) { completion(lookupError); return; }
        NSString *blob=[data base64EncodedStringWithOptions:0];
        [self requestPath:@"/git/blobs" method:@"POST" body:@{@"content":blob,@"encoding":@"base64"} completion:^(id blobResult,NSError *blobError) {
            if(blobError) { completion(blobError); return; }
            NSDictionary *entry=@{@"path":path,@"mode":@"100644",@"type":@"blob",@"sha":blobResult[@"sha"]};
            [self commitTreeEntries:@[entry] message:message retryCount:0 completion:completion];
        }];
    }];
}
- (void)uploadData:(NSData *)data toPath:(NSString *)path message:(NSString *)message completion:(void (^)(NSError *))completion {
    [self uploadNewData:data toPath:path message:message completion:completion];
}
- (void)listDirectory:(NSString *)path completion:(void (^)(NSArray<NSDictionary *> * _Nullable items, NSError * _Nullable error))completion {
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
- (void)moveFile:(NSString *)path toPath:(NSString *)destinationPath sha:(NSString *)sha message:(NSString *)message completion:(void (^)(NSError *))completion {
    if(!path.length || !destinationPath.length || !sha.length || [path isEqualToString:destinationPath]) {
        completion([NSError errorWithDomain:@"AbstractPai" code:400 userInfo:@{NSLocalizedDescriptionKey:@"移动路径无效或缺少文件 SHA，已取消操作。"}]);
        return;
    }
    NSString *sourceEncoded=[self encodedPath:path];
    NSString *destinationEncoded=[self encodedPath:destinationPath];
    [self requestPath:[NSString stringWithFormat:@"/contents/%@?ref=%@",sourceEncoded,self.branch] method:@"GET" body:nil completion:^(id source,NSError *sourceError) {
        if(sourceError) { completion(sourceError); return; }
        NSString *currentSHA=[source isKindOfClass:NSDictionary.class]?source[@"sha"]:nil;
        if(![currentSHA isKindOfClass:NSString.class] || ![currentSHA isEqualToString:sha]) {
            completion([NSError errorWithDomain:@"AbstractPai" code:409 userInfo:@{NSLocalizedDescriptionKey:@"源文件已发生变化，请刷新目录后重新移动。"}]);
            return;
        }
        [self requestPath:[NSString stringWithFormat:@"/contents/%@?ref=%@",destinationEncoded,self.branch] method:@"GET" body:nil completion:^(id existing,NSError *destinationError) {
            if(!destinationError) {
                completion([NSError errorWithDomain:@"AbstractPai" code:409 userInfo:@{NSLocalizedDescriptionKey:[NSString stringWithFormat:@"目标位置已存在：%@。为避免覆盖，移动已取消。",destinationPath]}]);
                return;
            }
            if(destinationError.code!=404) { completion(destinationError); return; }
            NSArray *entries=@[
                @{@"path":path,@"mode":@"100644",@"type":@"blob",@"sha":NSNull.null},
                @{@"path":destinationPath,@"mode":@"100644",@"type":@"blob",@"sha":currentSHA}
            ];
            [self commitTreeEntries:entries message:message retryCount:0 completion:completion];
        }];
    }];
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