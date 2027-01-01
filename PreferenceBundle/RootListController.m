#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "RepoAPI.h"

@interface ChouXiangPaiPrefs : PSListController <UIDocumentPickerDelegate>
@property(nonatomic,copy) NSString *destinationPath;
@end

@implementation ChouXiangPaiPrefs
- (void)viewDidLoad { [super viewDidLoad]; self.title=@"抽象派"; }
- (NSArray *)specifiers {
    if (!_specifiers) {
        NSMutableArray *items=[NSMutableArray array];
        PSSpecifier *(^group)(NSString *)=[PSSpecifier preferenceSpecifierNamed:nil target:nil set:nil get:nil detail:nil cell:PSGroupCell edit:nil];
        PSSpecifier *(^button)(NSString *,SEL)=^PSSpecifier *(NSString *name,SEL action) {
            return [PSSpecifier preferenceSpecifierNamed:name target:self set:nil get:nil detail:nil cell:PSButtonCell edit:action];
        };
        [items addObject:group(@"GitHub 连接")];
        [items addObject:button(@"设置 GitHub Token",@selector(configureToken))];
        [items addObject:group(@"软件源文件")];
        [items addObject:button(@"上传 DEB 到 pool/main",@selector(uploadDeb))];
        [items addObject:button(@"上传图标到 assets/icons",@selector(uploadIcon))];
        [items addObject:button(@"查看 Metadata 文件",@selector(listMetadata))];
        [items addObject:group(@"自动构建")];
        [items addObject:button(@"查看最近 GitHub Actions",@selector(checkBuild))];
        _specifiers=items;
    }
    return _specifiers;
}
- (void)alert:(NSString *)title message:(NSString *)message {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)configureToken {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"GitHub Token" message:@"Token 将保存在本机 Keychain。建议只授予目标软件源仓库的 Contents 读写权限及 Actions 只读权限。" preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.placeholder=@"github_pat_…"; f.secureTextEntry=YES; f.text=[[XPPRepoAPI shared] token]; }];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [[XPPRepoAPI shared] saveToken:a.textFields.firstObject.text?:@""]; [self alert:@"已保存" message:@"Token 已写入 Keychain。"]; }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)uploadDeb { self.destinationPath=@"pool/main/"; [self chooseFile]; }
- (void)uploadIcon { self.destinationPath=@"assets/icons/"; [self chooseFile]; }
- (void)chooseFile {
    NSArray *types=@[UTTypeItem];
    UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:YES];
    p.delegate=self; [self presentViewController:p animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url=urls.firstObject; if(!url)return;
    BOOL access=[url startAccessingSecurityScopedResource];
    NSData *data=[NSData dataWithContentsOfURL:url];
    if(access)[url stopAccessingSecurityScopedResource];
    if(!data.length){[self alert:@"读取失败" message:@"无法读取所选文件。"];return;}
    NSString *path=[self.destinationPath stringByAppendingString:url.lastPathComponent];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"确认上传" message:[NSString stringWithFormat:@"目标路径：%@\n文件大小：%.2f MB",path,(double)data.length/1048576.0] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"上传" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
        [[XPPRepoAPI shared] uploadData:data toPath:path message:[NSString stringWithFormat:@"上传 %@",url.lastPathComponent] completion:^(NSError *e){
            [self alert:e?@"上传失败":@"提交成功" message:e.localizedDescription?:@"已提交 GitHub，软件源仓库 Actions 将按现有流程处理。"];
        }];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)listMetadata {
    [[XPPRepoAPI shared] listDirectory:@"metadata/packages" completion:^(NSArray *items,NSError *e){
        if(e){[self alert:@"读取失败" message:e.localizedDescription];return;}
        NSMutableArray *names=[NSMutableArray array];
        for(NSDictionary *item in items) if([item[@"type"] isEqual:@"file"] && [item[@"name"] hasSuffix:@".json"]) [names addObject:item[@"name"]];
        [self alert:@"Metadata 文件" message:names.count?[names componentsJoinedByString:@"\n"]:@"目录中暂未发现 JSON 文件。"];
    }];
}
- (void)checkBuild {
    [[XPPRepoAPI shared] latestWorkflowStatus:^(NSDictionary *run,NSError *e){
        if(e){[self alert:@"查询失败" message:e.localizedDescription];return;}
        if(!run){[self alert:@"暂无记录" message:@"仓库尚未返回 Actions 运行记录。"];return;}
        NSString *msg=[NSString stringWithFormat:@"工作流：%@\n状态：%@\n结果：%@",run[@"name"]?:@"—",run[@"status"]?:@"—",run[@"conclusion"]?:@"运行中"];
        [self alert:@"最近 Actions" message:msg];
    }];
}
@end
