#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "RepoAPI.h"
#import <objc/runtime.h>

@interface XPExternalDataDocument : UIDocument
@property(nonatomic,strong) NSData *loadedData;
@property(nonatomic,strong) NSError *readError;
@end

@implementation XPExternalDataDocument
- (BOOL)readFromURL:(NSURL *)url error:(NSError **)outError {
    BOOL success=[super readFromURL:url error:outError];
    if(!success && outError && *outError) self.readError=*outError;
    return success;
}
- (BOOL)loadFromContents:(id)contents ofType:(NSString *)typeName error:(NSError **)outError {
    if([contents isKindOfClass:NSData.class]) {
        self.loadedData=[contents copy];
        return YES;
    }
    if([contents isKindOfClass:NSFileWrapper.class]) {
        NSData *data=[(NSFileWrapper *)contents regularFileContents];
        if(data) {
            self.loadedData=[data copy];
            return YES;
        }
    }
    if(outError) *outError=[NSError errorWithDomain:@"ChouXiangPai.UIDocument" code:2 userInfo:@{NSLocalizedDescriptionKey:@"UIDocument 已打开文件，但没有取得可用的文件数据。"}];
    return NO;
}
@end

@interface XPRepoBrowserController : UITableViewController
- (instancetype)initWithPath:(NSString *)path;
@property(nonatomic,copy) NSString *directoryPath;
@property(nonatomic,strong) NSArray<NSDictionary *> *entries;
@property(nonatomic,copy) void (^fileHandler)(NSDictionary *item, UIViewController *presenter);
- (void)reloadDirectory;
@end

@implementation XPRepoBrowserController
- (instancetype)initWithPath:(NSString *)path {
    if ((self=[super initWithStyle:UITableViewStyleInsetGrouped])) {
        _directoryPath=[path copy]?:@"";
        self.title=_directoryPath.length?_directoryPath.lastPathComponent:@"软件源文件";
        self.navigationItem.largeTitleDisplayMode=UINavigationItemLargeTitleDisplayModeNever;
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.rowHeight=64;
    self.refreshControl=[UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(reloadDirectory) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.prompt=self.directoryPath.length?self.directoryPath:@"oliixwxiilo/oliixwxiilo.github.io";
    [self reloadDirectory];
}
- (NSString *)formattedSize:(id)value {
    if (![value respondsToSelector:@selector(unsignedLongLongValue)]) return @"";
    unsigned long long bytes=[value unsignedLongLongValue];
    if(bytes<1024)return [NSString stringWithFormat:@"%llu B",bytes];
    if(bytes<1024*1024)return [NSString stringWithFormat:@"%.1f KB",(double)bytes/1024.0];
    if(bytes<1024ULL*1024ULL*1024ULL)return [NSString stringWithFormat:@"%.2f MB",(double)bytes/(1024.0*1024.0)];
    return [NSString stringWithFormat:@"%.2f GB",(double)bytes/(1024.0*1024.0*1024.0)];
}
- (void)reloadDirectory {
    if(!self.refreshControl.isRefreshing)[self.refreshControl beginRefreshing];
    [[XPPRepoAPI shared] listDirectory:self.directoryPath completion:^(NSArray *items,NSError *error) {
        [self.refreshControl endRefreshing];
        if(error) {
            UIAlertController *a=[UIAlertController alertControllerWithTitle:@"读取目录失败" message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"重试" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){[self reloadDirectory];}]];
            [a addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
            [self presentViewController:a animated:YES completion:nil];
            return;
        }
        NSMutableArray *sorted=[items mutableCopy]?:[NSMutableArray array];
        [sorted sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b) {
            BOOL ad=[a[@"type"] isEqual:@"dir"],bd=[b[@"type"] isEqual:@"dir"];
            if(ad!=bd)return ad?NSOrderedAscending:NSOrderedDescending;
            return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
        }];
        self.entries=sorted;
        self.tableView.backgroundView=nil;
        if(!sorted.count) {
            UILabel *empty=[UILabel new]; empty.text=@"此目录暂无文件"; empty.textColor=UIColor.secondaryLabelColor; empty.textAlignment=NSTextAlignmentCenter; self.tableView.backgroundView=empty;
        }
        [self.tableView reloadData];
    }];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.entries.count; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *identifier=@"XPRepoEntry";
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:identifier];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    NSDictionary *item=self.entries[indexPath.row];
    NSString *name=item[@"name"]?:@"未知文件";
    BOOL directory=[item[@"type"] isEqual:@"dir"];
    NSString *ext=name.pathExtension.lowercaseString;
    NSString *symbol=directory?@"folder.fill":([ext isEqual:@"deb"]?@"shippingbox":([@[@"png",@"jpg",@"jpeg",@"webp"] containsObject:ext]?@"photo":@"doc.text"));
    cell.imageView.image=[UIImage systemImageNamed:symbol];
    cell.textLabel.text=name;
    NSString *size=directory?@"文件夹":[self formattedSize:item[@"size"]];
    cell.detailTextLabel.text=size.length?size:(directory?@"打开目录":@"文件");
    cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
    cell.accessoryType=directory?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryDetailButton;
    cell.selectionStyle=UITableViewCellSelectionStyleDefault;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *item=self.entries[indexPath.row];
    if([item[@"type"] isEqual:@"dir"]) {
        XPRepoBrowserController *next=[[XPRepoBrowserController alloc] initWithPath:item[@"path"]?:[self.directoryPath stringByAppendingPathComponent:item[@"name"]?:@""]];
        next.fileHandler=self.fileHandler;
        [self.navigationController pushViewController:next animated:YES];
    } else if(self.fileHandler) self.fileHandler(item,self);
}
- (void)tableView:(UITableView *)tableView accessoryButtonTappedForRowWithIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *item=self.entries[indexPath.row];
    if(![item[@"type"] isEqual:@"dir"] && self.fileHandler)self.fileHandler(item,self);
}
@end

@interface XPMetadataListController : UITableViewController
@property(nonatomic,strong) NSArray<NSDictionary *> *entries;
@property(nonatomic,copy) void (^selectedHandler)(NSString *path);
@property(nonatomic,copy) void (^createHandler)(void);
- (void)reloadMetadata;
@end

@implementation XPMetadataListController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"Metadata 管理";
    self.navigationItem.largeTitleDisplayMode=UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.rowHeight=62;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(createMetadata)];
    self.refreshControl=[UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(reloadMetadata) forControlEvents:UIControlEventValueChanged];
    [self reloadMetadata];
}
- (void)createMetadata { if(self.createHandler)self.createHandler(); }
- (void)reloadMetadata {
    if(!self.refreshControl.isRefreshing)[self.refreshControl beginRefreshing];
    [[XPPRepoAPI shared] listDirectory:@"metadata/packages" completion:^(NSArray *items,NSError *error) {
        [self.refreshControl endRefreshing];
        if(error) {
            UIAlertController *a=[UIAlertController alertControllerWithTitle:@"读取 Metadata 失败" message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"重试" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self reloadMetadata];}]];
            [a addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
            [self presentViewController:a animated:YES completion:nil];
            return;
        }
        NSMutableArray *json=[NSMutableArray array];
        for(NSDictionary *item in items) {
            NSString *name=item[@"name"];
            if([item[@"type"] isEqual:@"file"] && [name isKindOfClass:NSString.class] && name.pathExtension.length && [name.pathExtension.lowercaseString isEqual:@"json"]) [json addObject:item];
        }
        [json sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b) {
            return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
        }];
        self.entries=json;
        self.tableView.backgroundView=nil;
        if(!json.count) {
            UILabel *empty=[UILabel new];
            empty.text=@"暂无 Metadata，点击右上角 + 新建";
            empty.textColor=UIColor.secondaryLabelColor;
            empty.textAlignment=NSTextAlignmentCenter;
            empty.numberOfLines=0;
            self.tableView.backgroundView=empty;
        }
        [self.tableView reloadData];
    }];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.entries.count; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *identifier=@"XPMetadataEntry";
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:identifier];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    NSDictionary *item=self.entries[indexPath.row];
    cell.textLabel.text=item[@"name"]?:@"未知 JSON";
    cell.textLabel.numberOfLines=2;
    cell.detailTextLabel.text=item[@"path"]?:@"metadata/packages";
    cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
    cell.imageView.image=[UIImage systemImageNamed:@"doc.text"];
    cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSString *path=self.entries[indexPath.row][@"path"];
    if(path.length && self.selectedHandler)self.selectedHandler(path);
}
@end

@interface XPMetadataEditorController : UIViewController
@property(nonatomic,strong) NSDictionary *metadata;
@property(nonatomic,copy) void (^saveHandler)(NSDictionary *updated);
@property(nonatomic,copy) void (^advancedHandler)(NSDictionary *metadata);
@property(nonatomic,strong) NSMutableDictionary<NSString *,UITextField *> *fields;
@property(nonatomic,strong) UITextView *descriptionView;
@end

@implementation XPMetadataEditorController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"Metadata 编辑";
    self.view.backgroundColor=UIColor.systemGroupedBackgroundColor;
    self.navigationItem.largeTitleDisplayMode=UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"保存" style:UIBarButtonItemStyleDone target:self action:@selector(save)];
    self.fields=[NSMutableDictionary dictionary];
    UIScrollView *scroll=[UIScrollView new]; scroll.translatesAutoresizingMaskIntoConstraints=NO; scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeInteractive;
    UIStackView *stack=[[UIStackView alloc] init]; stack.translatesAutoresizingMaskIntoConstraints=NO; stack.axis=UILayoutConstraintAxisVertical; stack.spacing=14;
    [self.view addSubview:scroll]; [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[[scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],[scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],[stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],[stack.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:16],[stack.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-16]]];
    UILabel *intro=[UILabel new]; intro.text=@"填写软件源 Metadata。软件包标识必须与 DEB 的 Package 完全一致；插件介绍支持多行输入。未修改的其他 JSON 字段会原样保留。"; intro.numberOfLines=0; intro.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]; intro.textColor=UIColor.secondaryLabelColor; [stack addArrangedSubview:intro];
    NSArray *keys=@[@"软件包标识",@"插件名称",@"当前版本",@"支持的系统",@"插件图标"];
    NSDictionary *hints=@{@"软件包标识":@"例如 com.example.package",@"插件名称":@"软件包在软件源中显示的名称",@"当前版本":@"例如 1.2.0",@"支持的系统":@"例如 iOS 15.0 及以上",@"插件图标":@"图标路径或软件源使用的图标标识"};
    for(NSString *key in keys) {
        UILabel *label=[UILabel new]; label.text=key; label.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline]; [stack addArrangedSubview:label];
        UITextField *field=[UITextField new]; field.borderStyle=UITextBorderStyleRoundedRect; field.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor; field.placeholder=hints[key]; field.text=[self.metadata[key] isKindOfClass:NSString.class]?self.metadata[key]:@""; field.clearButtonMode=UITextFieldViewModeWhileEditing; field.autocorrectionType=UITextAutocorrectionTypeNo;
        if([key isEqual:@"软件包标识"]||[key isEqual:@"插件图标"])field.autocapitalizationType=UITextAutocapitalizationTypeNone;
        [stack addArrangedSubview:field]; self.fields[key]=field;
    }
    UILabel *descLabel=[UILabel new]; descLabel.text=@"插件介绍"; descLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline]; [stack addArrangedSubview:descLabel];
    self.descriptionView=[UITextView new]; self.descriptionView.translatesAutoresizingMaskIntoConstraints=NO; self.descriptionView.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody]; self.descriptionView.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor; self.descriptionView.layer.cornerRadius=10; self.descriptionView.layer.borderWidth=0.5; self.descriptionView.layer.borderColor=UIColor.separatorColor.CGColor; self.descriptionView.text=[self.metadata[@"插件介绍"] isKindOfClass:NSString.class]?self.metadata[@"插件介绍"]:@""; [stack addArrangedSubview:self.descriptionView]; [self.descriptionView.heightAnchor constraintGreaterThanOrEqualToConstant:150].active=YES;
    UILabel *note=[UILabel new]; note.text=@"更新日志等数组或嵌套结构请使用高级 JSON 编辑器。"; note.numberOfLines=0; note.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]; note.textColor=UIColor.secondaryLabelColor; [stack addArrangedSubview:note];
    UIButton *advanced=[UIButton buttonWithType:UIButtonTypeSystem]; [advanced setTitle:@"打开高级 JSON 编辑器" forState:UIControlStateNormal]; advanced.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading; [advanced addTarget:self action:@selector(openAdvanced) forControlEvents:UIControlEventTouchUpInside]; [stack addArrangedSubview:advanced];
}
- (NSDictionary *)updatedMetadata {
    NSMutableDictionary *updated=[self.metadata mutableCopy]?:[NSMutableDictionary dictionary];
    for(NSString *key in self.fields) {
        NSString *value=[self.fields[key].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]?:@"";
        if(value.length)updated[key]=value; else [updated removeObjectForKey:key];
    }
    NSString *description=[self.descriptionView.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]?:@"";
    if(description.length)updated[@"插件介绍"]=description; else [updated removeObjectForKey:@"插件介绍"];
    return updated;
}
- (void)save { if(self.saveHandler)self.saveHandler([self updatedMetadata]); }
- (void)openAdvanced { if(self.advancedHandler)self.advancedHandler([self updatedMetadata]); }
@end

@interface ChouXiangPaiHomeController : UITableViewController <UIDocumentPickerDelegate>
@property(nonatomic,strong) NSString *uploadDirectory;
@property(nonatomic,strong) NSString *selectedMetadataPath;
@property(nonatomic,strong) NSString *selectedMetadataSHA;
@property(nonatomic,strong) NSString *browsePath;
@property(nonatomic,weak) UIViewController *activePresenter;
@property(nonatomic,weak) UIDocumentPickerViewController *activeDocumentPicker;
@property(nonatomic,assign) BOOL documentPickerCallbackReceived;
@end

@implementation ChouXiangPaiHomeController
- (UIViewController *)visiblePresenter {
    UIViewController *base=self.activePresenter;
    if(!base || !base.viewIfLoaded.window) base=self;
    UIViewController *top=base.navigationController.topViewController?:base;
    while(top.presentedViewController && !top.presentedViewController.isBeingDismissed) top=top.presentedViewController;
    return top;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"丑象派";
    self.navigationItem.largeTitleDisplayMode=UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.rowHeight=72;
    self.tableView.backgroundColor=UIColor.systemGroupedBackgroundColor;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(xp_receiveExternalDocument:) name:@"XPReceiveExternalDocument" object:nil];
}
- (void)xp_receiveExternalDocument:(NSNotification *)notification {
    NSURL *url=[notification.object isKindOfClass:NSURL.class]?notification.object:nil;
    if(!url) return;
    NSLog(@"[ChouXiangPai] Received external document URL: %@",url.absoluteString);
    self.uploadDirectory=[@[@"png",@"jpg",@"jpeg",@"webp"] containsObject:url.pathExtension.lowercaseString]?@"assets/icons":@"pool/main";
    [self continueWithPickedDocumentURL:url];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section==0?3:3; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section==0?@"GitHub 软件源":@"仓库内容与状态";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *identifier=@"XPHomeAction";
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:identifier];
    if(!cell) cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    NSArray *titles=@[@"连接设置 / Token",@"上传 DEB",@"上传图片到 assets/icons",@"文件浏览 / 图片预览 / 替换 / 删除",@"Metadata 管理 / 新建 / 编辑",@"查看最近构建状态"];
    NSArray *details=@[@"配置 GitHub Fine-grained PAT 并测试连接",@"支持发布当前版本或归档历史版本",@"支持 PNG、JPG、JPEG、WEBP",@"浏览仓库文件，支持预览、替换和删除",@"维护软件包 Metadata 与高级 JSON",@"查看 GitHub Actions 最近一次构建"];
    NSArray *symbols=@[@"key.horizontal",@"shippingbox",@"photo",@"folder",@"doc.text.magnifyingglass",@"hammer"];
    NSInteger index=indexPath.section*3+indexPath.row;
    cell.textLabel.text=titles[index];
    cell.textLabel.numberOfLines=2;
    cell.detailTextLabel.text=details[index];
    cell.detailTextLabel.numberOfLines=2;
    cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
    cell.imageView.image=[UIImage systemImageNamed:symbols[index]];
    cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSInteger index=indexPath.section*3+indexPath.row;
    switch(index) {
        case 0: [self configureRepository:nil]; break;
        case 1: [self chooseDeb:nil]; break;
        case 2: [self chooseIcon:nil]; break;
        case 3: [self browseRepository:nil]; break;
        case 4: [self manageMetadata:nil]; break;
        case 5: [self checkBuildStatus:nil]; break;
    }
}
- (void)showMessage:(NSString *)title message:(NSString *)message { UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert]; [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]]; [[self visiblePresenter] presentViewController:a animated:YES completion:nil]; }
- (void)configureRepository:(id)specifier {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"GitHub 连接设置" message:@"仓库已预设为 oliixwxiilo/oliixwxiilo.github.io，分支 main。请输入具有 Contents 读写权限的 Fine-grained PAT。建议同时授予 Actions 只读权限。留空不会覆盖现有 Token；如需清除，请使用单独的清除操作。" preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.placeholder=@"github_pat_…"; f.secureTextEntry=YES; f.text=[[XPPRepoAPI shared] token]; }];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"保存并测试" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
        NSString *t=[a.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]?:@"";
        if(!t.length){[self showMessage:@"Token 未填写" message:@"为避免误删已保存的 Token，本次没有修改连接设置。"];return;}
        NSError *saveError=nil;
        if(![[XPPRepoAPI shared] saveToken:t error:&saveError]) {
            [self showMessage:@"Token 保存失败" message:saveError.localizedDescription?:@"无法写入 iPhone Keychain。"];
            return;
        }
        [[XPPRepoAPI shared] requestPath:@"/contents/README.md?ref=main" method:@"GET" body:nil completion:^(id result,NSError *e){ [self showMessage:e?@"连接失败":@"连接成功" message:e.localizedDescription?:@"已成功读取软件源 README.md。Token 已保存并通过 Keychain 读回验证。"]; }];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"清除已保存 Token" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){
        UIAlertController *confirm=[UIAlertController alertControllerWithTitle:@"确认清除 Token？" message:@"清除后，上传、文件管理和 Actions 查询都需要重新配置 Token。" preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"确认清除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){[[XPPRepoAPI shared] saveToken:@"" error:nil];[self showMessage:@"已清除 Token" message:@"GitHub 连接凭据已从设备 Keychain 清除。"]; }]];
        [[self visiblePresenter] presentViewController:confirm animated:YES completion:nil];
    }]];
    [[self visiblePresenter] presentViewController:a animated:YES completion:nil];
}
- (void)chooseDeb:(id)specifier { self.uploadDirectory=@"pool/main"; [self presentPickerForTypes:@[UTTypeItem] ]; }
- (void)chooseIcon:(id)specifier { self.uploadDirectory=@"assets/icons"; [self presentPickerForTypes:@[UTTypeImage] ]; }
static NSString *XPFileErrorDetails(NSError *error);
- (void)presentPickerForTypes:(NSArray<UTType *> *)types {
    // Use Apple's modern document-picker API (iOS 14+) and request an app-owned copy.
    // Full-screen presentation follows the stable pattern used by other iOS file-picker clients.
    UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:NO];
    picker.delegate=self;
    picker.allowsMultipleSelection=NO;
    picker.modalPresentationStyle=UIModalPresentationFullScreen;
    NSLog(@"[ChouXiangPai] Present modern OPEN picker asCopy=NO, types=%@",[types valueForKey:@"identifier"]);
    [self presentDocumentPickerWithDiagnostics:picker];
}
- (void)presentDocumentPickerWithDiagnostics:(UIDocumentPickerViewController *)picker {
    self.activeDocumentPicker=picker;
    self.documentPickerCallbackReceived=NO;
    __weak typeof(self) weakSelf=self;
    __weak UIDocumentPickerViewController *weakPicker=picker;
    UIViewController *presenter=[self visiblePresenter];
    [presenter presentViewController:picker animated:YES completion:^{
        NSLog(@"[ChouXiangPai] Document picker presentation completed. mode=%ld",(long)picker.documentPickerMode);
    }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(30*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        typeof(self) strongSelf=weakSelf;
        UIDocumentPickerViewController *activePicker=weakPicker;
        if(!strongSelf || !activePicker || strongSelf.activeDocumentPicker!=activePicker || strongSelf.documentPickerCallbackReceived || !activePicker.presentingViewController) return;
        NSLog(@"[ChouXiangPai] DIAGNOSTIC: picker is still presented after 30s and no selection/cancel callback was received.");
        UIAlertController *notice=[UIAlertController alertControllerWithTitle:@"文件选择尚未返回" message:@"丑象派已经成功打开系统文件选择器，但暂时没有收到 iOS 返回的文件选择或取消回调。这不是文件读取权限错误。\n\n如果你点击 iCloud 文件后没有反应，请先取消选择器，再到系统「文件」App 中长按该文件，选择「共享」→「丑象派」上传。\n\n此提示用于定位系统文件提供者交互问题，不会影响当前选择器。" preferredStyle:UIAlertControllerStyleAlert];
        [notice addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
        UIViewController *top=activePicker;
        while(top.presentedViewController && !top.presentedViewController.isBeingDismissed) top=top.presentedViewController;
        if(!top.presentedViewController) [top presentViewController:notice animated:YES completion:nil];
    });
}
- (void)continueWithPickedDocumentURL:(NSURL *)url {
    if(!url) {
        [self showMessage:@"未选择文件" message:@"文件选择器没有返回可用的文件地址，请重新选择。"];
        return;
    }
    // UIDocumentPickerModeImport returns an app-readable imported copy.
    NSLog(@"[ChouXiangPai] Imported document callback: %@ (fileURL=%d, exists=%d, URL=%@)",url.lastPathComponent,url.isFileURL,[[NSFileManager defaultManager] fileExistsAtPath:url.path],url.absoluteString);
    [self handlePickedDocumentURL:url securityScopeStarted:NO];
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    self.documentPickerCallbackReceived=YES; self.activeDocumentPicker=nil;
    NSLog(@"[ChouXiangPai] didPickDocumentsAtURLs callback: count=%lu",(unsigned long)urls.count);
    [self continueWithPickedDocumentURL:urls.firstObject];
}
// Compatibility callback for older document-picker implementations.
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentAtURL:(NSURL *)url {
    self.documentPickerCallbackReceived=YES; self.activeDocumentPicker=nil;
    NSLog(@"[ChouXiangPai] didPickDocumentAtURL callback: URL=%@",url.absoluteString);
    [self continueWithPickedDocumentURL:url];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    self.documentPickerCallbackReceived=YES; self.activeDocumentPicker=nil;
    objc_setAssociatedObject(self,@selector(handleImportedCopyURL:),nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSLog(@"[ChouXiangPai] Document picker cancelled.");
}
static NSString *XPFileErrorDetails(NSError *error) {
    if(!error) return @"系统没有提供具体错误信息。";
    NSMutableArray<NSString *> *parts=[NSMutableArray array];
    NSError *current=error;
    for(NSUInteger i=0;current && i<5;i++) {
        NSString *description=current.localizedDescription?:@"未知错误";
        [parts addObject:[NSString stringWithFormat:@"%@（%@，错误码 %ld）：%@",i?@"底层错误":@"系统错误",current.domain,(long)current.code,description]];
        current=current.userInfo[NSUnderlyingErrorKey];
    }
    return [parts componentsJoinedByString:@"\\n"];
}
- (void)readPickedFileAtURL:(NSURL *)url securityScopeStarted:(BOOL)access completion:(void (^)(NSData *data, NSError *error, BOOL scopeGranted, NSString *trace))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        NSError *coordinationError=nil;
        __block NSError *readError=nil;
        __block NSData *data=nil;
        __block BOOL accessorEntered=NO;
        __block NSURL *coordinatedResultURL=nil;
        BOOL scopeGranted=access;
        BOOL startAccessAttempted=NO;
        if(!scopeGranted) {
            startAccessAttempted=YES;
            scopeGranted=[url startAccessingSecurityScopedResource];
        }
        NSLog(@"[ChouXiangPai] Coordinated upload read begin: URL=%@, scopeGranted=%d, startAccessAttempted=%d, pickerScopeAlreadyStarted=%d",url.absoluteString,scopeGranted,startAccessAttempted,access);

        if(!url.isFileURL) {
            readError=[NSError errorWithDomain:@"ChouXiangPai.FileProvider" code:1 userInfo:@{NSLocalizedDescriptionKey:@"文件提供者返回的不是本地 file URL，无法执行协调读取。",NSURLErrorKey:url}];
        } else {
            NSFileCoordinator *coordinator=[[NSFileCoordinator alloc] initWithFilePresenter:nil];
            [coordinator coordinateReadingItemAtURL:url
                                             options:NSFileCoordinatorReadingForUploading
                                               error:&coordinationError
                                          byAccessor:^(NSURL *coordinatedURL) {
                accessorEntered=YES;
                coordinatedResultURL=coordinatedURL;
                NSLog(@"[ChouXiangPai] NSFileCoordinatorReadingForUploading accessor URL=%@",coordinatedURL.absoluteString);
                NSError *innerReadError=nil;
                NSData *readData=[NSData dataWithContentsOfURL:coordinatedURL options:0 error:&innerReadError];
                if(readData.length>0) {
                    data=[readData copy];
                } else if(innerReadError) {
                    readError=innerReadError;
                } else {
                    readError=[NSError errorWithDomain:@"ChouXiangPai.FileProvider" code:2 userInfo:@{NSLocalizedDescriptionKey:@"文件提供者已完成协调，但返回的上传副本为空。",NSFilePathErrorKey:coordinatedURL.path?:@""}];
                }
            }];
            if(!data && !readError) readError=coordinationError;
            if(!data && !readError) {
                readError=[NSError errorWithDomain:@"ChouXiangPai.FileProvider" code:3 userInfo:@{NSLocalizedDescriptionKey:@"文件协调读取未返回数据，也没有提供具体错误。",NSFilePathErrorKey:url.path?:@""}];
            }
        }

        if(scopeGranted) [url stopAccessingSecurityScopedResource];
        NSString *trace=[NSString stringWithFormat:@"安全作用域：%@\n手动授权尝试：%@\n选择器已提供授权：%@\n文件协调：%@\n协调后 URL：%@\n协调错误：%@\n实际读取错误：%@",
            scopeGranted?@"已取得":@"未取得",
            startAccessAttempted?@"是":@"否（选择器已传入授权）",
            access?@"是":@"否",
            accessorEntered?@"已进入 accessor":@"未进入 accessor",
            coordinatedResultURL.absoluteString?:@"（无，未取得协调 URL）",
            coordinationError?XPFileErrorDetails(coordinationError):@"无",
            readError?XPFileErrorDetails(readError):@"无"];
        NSLog(@"[ChouXiangPai] Coordinated upload read %@: %@, bytes=%lu, trace=%@",data?@"success":@"failed",url.lastPathComponent,(unsigned long)data.length,trace);
        dispatch_async(dispatch_get_main_queue(),^{ if(completion) completion(data,readError,scopeGranted,trace); });
    });
}
- (void)handlePickedDocumentURL:(NSURL *)url securityScopeStarted:(BOOL)securityScopeStarted {
    NSDictionary *replace=objc_getAssociatedObject(self,@selector(documentPicker:didPickDocumentsAtURLs:));
    BOOL isReplacement=[replace isKindOfClass:NSDictionary.class] && replace[@"replacePath"];
    NSString *ext=url.pathExtension.lowercaseString;
    if(!isReplacement && [self.uploadDirectory isEqual:@"assets/icons"] && ![@[@"png",@"jpg",@"jpeg",@"webp"] containsObject:ext]) {
        if(securityScopeStarted)[url stopAccessingSecurityScopedResource];
        [self showMessage:@"图片格式不支持" message:@"软件源图标只接受 PNG、JPG、JPEG、WEBP。"];
        return;
    }
    [self showBusy:@"正在从文件提供者读取文件（iCloud 文件可能需要先下载）…"];
    [self readPickedFileAtURL:url securityScopeStarted:securityScopeStarted completion:^(NSData *data,NSError *readError,BOOL scopeGranted,NSString *trace) {
        [self hideBusy];
        if(!data) {
            NSString *urlType=url.isFileURL?@"file URL":(url.scheme?:@"未知"); NSString *diagnostic=[NSString stringWithFormat:@"文件：%@\nURL 类型：%@\n原始 URL：%@\n\n%@\n\n最终错误：%@",url.lastPathComponent,urlType,url.absoluteString?:@"（无）",trace?:@"（没有诊断信息）",XPFileErrorDetails(readError)]; [self showMessage:@"读取失败" message:diagnostic];
            return;
        }
        if(isReplacement) {
            NSString *path=replace[@"replacePath"];
            NSString *sha=replace[@"replaceSHA"];
            UIAlertController *confirm=[UIAlertController alertControllerWithTitle:@"确认替换文件" message:[NSString stringWithFormat:@"原路径：%@\n新文件：%@\n大小：%.2f MB\n\n这会覆盖仓库中的现有文件。",path,url.lastPathComponent,(double)data.length/1048576.0] preferredStyle:UIAlertControllerStyleAlert];
            [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            [confirm addAction:[UIAlertAction actionWithTitle:@"确认替换" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[self showBusy:@"正在替换文件…"]; [[XPPRepoAPI shared] replaceData:data toPath:path sha:sha message:[NSString stringWithFormat:@"替换文件：%@",path] completion:^(NSError *e){[self hideBusy]; if(!e && [self.activePresenter isKindOfClass:XPRepoBrowserController.class]) [(XPRepoBrowserController *)self.activePresenter reloadDirectory]; [self showMessage:e?@"替换失败":@"替换成功" message:e.localizedDescription?:path];}];}]];
            [[self visiblePresenter] presentViewController:confirm animated:YES completion:nil];
            objc_setAssociatedObject(self,@selector(documentPicker:didPickDocumentsAtURLs:),nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return;
        }
        NSString *name=url.lastPathComponent;
        if ([self.uploadDirectory isEqual:@"pool/main"]) {
            UIAlertController *choice=[UIAlertController alertControllerWithTitle:@"选择 DEB 目录" message:[NSString stringWithFormat:@"%@ · %.2f MB\n默认发布目录为 pool/main。",name,(double)data.length/1048576.0] preferredStyle:UIAlertControllerStyleActionSheet];
            [choice addAction:[UIAlertAction actionWithTitle:@"上传到 pool/main（当前版本）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){ [self confirmAndUploadData:data path:[@"pool/main" stringByAppendingPathComponent:name] message:@"发布软件包：上传 DEB"]; }]];
            [choice addAction:[UIAlertAction actionWithTitle:@"上传到 pool/old（历史版本）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){ [self askOldPackageFolderForName:name data:data]; }]];
            [choice addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            UIPopoverPresentationController *pop=choice.popoverPresentationController; pop.sourceView=self.view; pop.sourceRect=CGRectMake(self.view.bounds.size.width/2,self.view.bounds.size.height/2,1,1); [[self visiblePresenter] presentViewController:choice animated:YES completion:nil];
        } else {
            [self confirmAndUploadData:data path:[self.uploadDirectory stringByAppendingPathComponent:name] message:@"更新软件源图标"];
        }
    }];
}
- (void)askOldPackageFolderForName:(NSString *)name data:(NSData *)data {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"历史版本目录" message:@"请输入插件名称目录，例如 PanoramicView。" preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.placeholder=@"插件名称"; }];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"继续" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ NSString *folder=[a.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if(!folder.length || [folder containsString:@"/"] || [folder containsString:@".."]){[self showMessage:@"目录名称无效" message:@"请输入不含斜杠的插件目录名称。"] ;return;} NSString *path=[NSString stringWithFormat:@"pool/old/%@/%@",folder,name]; [self confirmAndUploadData:data path:path message:@"归档历史版本 DEB"]; }]];
    [[self visiblePresenter] presentViewController:a animated:YES completion:nil];
}
- (void)confirmAndUploadData:(NSData *)data path:(NSString *)path message:(NSString *)message {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"确认上传" message:[NSString stringWithFormat:@"目标：%@\n大小：%.2f MB\n\n若目标路径已存在，丑象派会拒绝上传，避免意外覆盖。",path,(double)data.length/1048576.0] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"上传并提交" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [self uploadData:data path:path message:message]; }]];
    [[self visiblePresenter] presentViewController:a animated:YES completion:nil];
}
- (void)uploadData:(NSData *)data path:(NSString *)path message:(NSString *)message {
    [self showBusy:@"正在上传并提交 GitHub…"];
    [[XPPRepoAPI shared] uploadData:data toPath:path message:message completion:^(NSError *e){ [self hideBusy]; if(e){[self showMessage:@"上传失败" message:e.localizedDescription];return;} [self showMessage:@"提交成功" message:[NSString stringWithFormat:@"已提交：%@\nGitHub Actions 将自动生成 Sileo 索引并部署。可稍后查看构建状态。",path]]; }];
}

- (void)browseRepository:(id)specifier {
    XPRepoBrowserController *browser=[[XPRepoBrowserController alloc] initWithPath:@""];
    __weak typeof(self) weakSelf=self;
    browser.fileHandler=^(NSDictionary *item,UIViewController *presenter){weakSelf.activePresenter=presenter; [weakSelf manageRepositoryFile:item];};
    if(self.navigationController)[self.navigationController pushViewController:browser animated:YES];
    else {UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:browser]; [[self visiblePresenter] presentViewController:nav animated:YES completion:nil];}
}
- (void)manageRepositoryFile:(NSDictionary *)item {
    NSString *path=item[@"path"]?:@""; NSString *name=item[@"name"]?:path.lastPathComponent; NSString *sha=item[@"sha"];
    NSString *ext=name.pathExtension.lowercaseString; BOOL image=[@[@"png",@"jpg",@"jpeg",@"webp"] containsObject:ext];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:name message:path preferredStyle:UIAlertControllerStyleActionSheet];
    if(image)[a addAction:[UIAlertAction actionWithTitle:@"预览图片" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self previewImageAtPath:path sha:sha];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"替换文件（需确认）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self replaceRepositoryFileAtPath:path sha:sha image:image];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"删除文件（不可撤销）" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[self confirmDeletePath:path sha:sha];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    UIViewController *presenter=[self visiblePresenter];
    UIPopoverPresentationController *pop=a.popoverPresentationController; pop.sourceView=presenter.view; pop.sourceRect=CGRectMake(presenter.view.bounds.size.width/2,presenter.view.bounds.size.height/2,1,1); [presenter presentViewController:a animated:YES completion:nil];
}
- (void)previewImageAtPath:(NSString *)path sha:(NSString *)sha {
    [self showBusy:@"正在下载图片预览…"];
    [[XPPRepoAPI shared] fetchFileData:path completion:^(NSData *data,NSString *freshSHA,NSError *e){[self hideBusy]; if(e){[self showMessage:@"预览失败" message:e.localizedDescription];return;} UIImage *image=[UIImage imageWithData:data]; if(!image){[self showMessage:@"预览失败" message:@"文件不是可识别的图片。"];return;}
        UIViewController *vc=[UIViewController new]; vc.title=path.lastPathComponent; vc.view.backgroundColor=UIColor.systemBackgroundColor; UIImageView *iv=[[UIImageView alloc] initWithImage:image]; iv.translatesAutoresizingMaskIntoConstraints=NO; iv.contentMode=UIViewContentModeScaleAspectFit; [vc.view addSubview:iv]; [NSLayoutConstraint activateConstraints:@[[iv.topAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.topAnchor constant:8],[iv.bottomAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.bottomAnchor constant:-8],[iv.leadingAnchor constraintEqualToAnchor:vc.view.leadingAnchor constant:8],[iv.trailingAnchor constraintEqualToAnchor:vc.view.trailingAnchor constant:-8]]]; [[[self visiblePresenter] navigationController] pushViewController:vc animated:YES];
    }];
}
- (void)replaceRepositoryFileAtPath:(NSString *)path sha:(NSString *)sha image:(BOOL)image {
    self.uploadDirectory=[path stringByDeletingLastPathComponent]; self.browsePath=path;
    NSArray *types=image?@[UTTypeImage]:@[UTTypeItem];
    UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:NO];
    picker.delegate=self; picker.allowsMultipleSelection=NO; picker.modalPresentationStyle=UIModalPresentationFullScreen;
    NSLog(@"[ChouXiangPai] Present modern OPEN replacement picker asCopy=NO, types=%@",[types valueForKey:@"identifier"]);
    objc_setAssociatedObject(self,@selector(documentPicker:didPickDocumentsAtURLs:),@{@"replacePath":path,@"replaceSHA":sha?:@"",@"image":@(image)},OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self presentDocumentPickerWithDiagnostics:picker];
}
- (void)confirmDeletePath:(NSString *)path sha:(NSString *)sha {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"确认永久删除？" message:[NSString stringWithFormat:@"将从软件源仓库删除：\n%@\n\n此操作会产生 Git 提交，且无法通过丑象派自动恢复。",path] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确认删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[self showBusy:@"正在删除文件…"]; [[XPPRepoAPI shared] deleteFile:path sha:sha message:[NSString stringWithFormat:@"删除文件：%@",path] completion:^(NSError *e){[self hideBusy]; if(!e && [self.activePresenter isKindOfClass:XPRepoBrowserController.class]) [(XPRepoBrowserController *)self.activePresenter reloadDirectory]; [self showMessage:e?@"删除失败":@"删除成功" message:e.localizedDescription?:path];}];}]];
    [[self visiblePresenter] presentViewController:a animated:YES completion:nil];
}

- (void)manageMetadata:(id)specifier {
    XPMetadataListController *list=[XPMetadataListController new];
    __weak typeof(self) weakSelf=self;
    __weak XPMetadataListController *weakList=list;
    list.selectedHandler=^(NSString *path){weakSelf.activePresenter=weakList; [weakSelf editMetadataAtPath:path];};
    list.createHandler=^{weakSelf.activePresenter=weakList; [weakSelf createMetadata];};
    if(self.navigationController)[self.navigationController pushViewController:list animated:YES];
    else {
        UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:list];
        [[self visiblePresenter] presentViewController:nav animated:YES completion:nil];
    }
}
- (void)createMetadata {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"新建资料" message:@"请输入准确的软件包标识（Package 字段）。" preferredStyle:UIAlertControllerStyleAlert]; [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"com.example.package";}];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"继续" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ NSString *pid=[(a.textFields.firstObject.text?:@"") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if(!pid.length)return; if([pid containsString:@"/"] || [pid containsString:@".."]){[self showMessage:@"软件包标识无效" message:@"Package 标识不能包含路径分隔符。"] ;return;} self.selectedMetadataPath=[NSString stringWithFormat:@"metadata/packages/%@.json",pid]; self.selectedMetadataSHA=nil; [self editMetadataText:@{@"软件包标识":pid}]; }]]; [[self visiblePresenter] presentViewController:a animated:YES completion:nil];
}
- (void)editMetadataAtPath:(NSString *)path {
    [self showBusy:@"正在读取 JSON…"];
    [[XPPRepoAPI shared] fetchTextFile:path completion:^(NSString *content,NSString *sha,NSError *e){ [self hideBusy]; if(e){[self showMessage:@"读取失败" message:e.localizedDescription];return;} self.selectedMetadataPath=path; self.selectedMetadataSHA=sha; NSData *d=[content dataUsingEncoding:NSUTF8StringEncoding]; NSDictionary *obj=[NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil]; if(![obj isKindOfClass:NSDictionary.class]){[self showMessage:@"JSON 格式错误" message:@"无法解析该资料文件。"];return;} [self editMetadataText:obj]; }];
}
- (void)editMetadataText:(NSDictionary *)metadata {
    XPMetadataEditorController *editor=[XPMetadataEditorController new];
    editor.metadata=[metadata copy]?:@{};
    __weak typeof(self) weakSelf=self;
    editor.saveHandler=^(NSDictionary *updated){[weakSelf saveMetadata:updated];};
    editor.advancedHandler=^(NSDictionary *current){[weakSelf advancedJSONEditor:current];};
    UIViewController *presenter=[self visiblePresenter];
    UINavigationController *nav=presenter.navigationController;
    if(nav)[nav pushViewController:editor animated:YES];
    else {
        UINavigationController *editorNav=[[UINavigationController alloc] initWithRootViewController:editor];
        [presenter presentViewController:editorNav animated:YES completion:nil];
    }
}
- (void)advancedJSONEditor:(NSDictionary *)metadata {
    NSString *json=[[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:metadata options:NSJSONWritingPrettyPrinted|NSJSONWritingSortedKeys error:nil] encoding:NSUTF8StringEncoding];
    UIViewController *vc=[UIViewController new]; vc.title=@"JSON 编辑器"; vc.view.backgroundColor=UIColor.systemBackgroundColor; UITextView *tv=[UITextView new]; tv.translatesAutoresizingMaskIntoConstraints=NO; tv.font=[UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular]; tv.text=json; tv.autocapitalizationType=UITextAutocapitalizationTypeNone; tv.autocorrectionType=UITextAutocorrectionTypeNo; tv.spellCheckingType=UITextSpellCheckingTypeNo; [vc.view addSubview:tv]; [NSLayoutConstraint activateConstraints:@[[tv.topAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.topAnchor constant:8],[tv.bottomAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.bottomAnchor constant:-8],[tv.leadingAnchor constraintEqualToAnchor:vc.view.leadingAnchor constant:8],[tv.trailingAnchor constraintEqualToAnchor:vc.view.trailingAnchor constant:-8]]]; vc.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"保存" style:UIBarButtonItemStyleDone target:self action:@selector(saveAdvancedJSON:)]; objc_setAssociatedObject(self,@selector(saveAdvancedJSON:),tv,OBJC_ASSOCIATION_RETAIN_NONATOMIC); [[[self visiblePresenter] navigationController] pushViewController:vc animated:YES];
}
- (void)saveAdvancedJSON:(id)sender {
    UITextView *tv=objc_getAssociatedObject(self,@selector(saveAdvancedJSON:)); NSData *d=[tv.text dataUsingEncoding:NSUTF8StringEncoding]; NSError *e=nil; id obj=[NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:&e];
    if(![obj isKindOfClass:NSDictionary.class]){[self showMessage:@"JSON 无效" message:e.localizedDescription?:@"顶层必须是 JSON 对象。"];return;}
    [self saveMetadata:obj];
}
- (void)saveMetadata:(NSDictionary *)metadata {
    NSString *pid=metadata[@"软件包标识"]; if(![pid isKindOfClass:NSString.class]||!pid.length){[self showMessage:@"缺少软件包标识" message:@"必须填写与 DEB Control 的 Package 完全一致的值。"];return;}
    if([pid containsString:@"/"]||[pid containsString:@".."]){[self showMessage:@"软件包标识无效" message:@"Package 不能包含路径分隔符。"];return;}
    if(self.selectedMetadataPath.length && ![[self.selectedMetadataPath.lastPathComponent stringByDeletingPathExtension] isEqualToString:pid]){[self showMessage:@"不能直接修改软件包标识" message:@"当前文件名与软件包标识绑定。若要更换 Package，请新建对应 Metadata 文件，再处理旧文件。"];return;}
    NSError *e=nil; NSData *d=[NSJSONSerialization dataWithJSONObject:metadata options:NSJSONWritingPrettyPrinted|NSJSONWritingSortedKeys error:&e]; if(!d){[self showMessage:@"JSON 编码失败" message:e.localizedDescription];return;}
    NSString *text=[[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding]; NSString *path=self.selectedMetadataPath?:[NSString stringWithFormat:@"metadata/packages/%@.json",pid];
    [self showBusy:@"正在保存 Metadata…"]; [[XPPRepoAPI shared] saveText:text toPath:path sha:self.selectedMetadataSHA message:@"维护插件 Metadata 资料" completion:^(NSError *err){[self hideBusy]; if(!err) self.selectedMetadataSHA=nil; if(!err && [self.activePresenter isKindOfClass:XPMetadataListController.class]) [(XPMetadataListController *)self.activePresenter reloadMetadata]; if(!err){UINavigationController *nav=[[self visiblePresenter] navigationController]; if([nav.topViewController.title isEqual:@"JSON 编辑器"] || [nav.topViewController.title isEqual:@"Metadata 编辑"]) [nav popViewControllerAnimated:YES];} [self showMessage:err?@"保存失败":@"保存成功" message:err.localizedDescription?:[NSString stringWithFormat:@"%@ 已提交。仓库 Actions 将重新生成详情页。",path]];}];
}
- (void)checkBuildStatus:(id)specifier {
    [self showBusy:@"正在查询 GitHub Actions…"];
    [[XPPRepoAPI shared] latestWorkflowStatus:^(NSDictionary *run,NSError *e){[self hideBusy]; if(e){[self showMessage:@"查询失败" message:e.localizedDescription];return;} if(!run){[self showMessage:@"暂无构建记录" message:@"仓库尚未返回 Actions 运行记录。"] ;return;} NSString *message=[NSString stringWithFormat:@"工作流：%@\n状态：%@\n结果：%@\n分支：%@\n提交：%@",run[@"name"]?:@"—",run[@"status"]?:@"—",run[@"conclusion"]?:@"运行中",run[@"head_branch"]?:@"—",[run[@"head_sha"] description]?:@"—"]; UIAlertController *a=[UIAlertController alertControllerWithTitle:@"最近构建" message:message preferredStyle:UIAlertControllerStyleAlert]; [a addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]]; [a addAction:[UIAlertAction actionWithTitle:@"打开 GitHub Actions" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/oliixwxiilo/oliixwxiilo.github.io/actions"] options:@{} completionHandler:nil];}]]; [[self visiblePresenter] presentViewController:a animated:YES completion:nil];}];
}
- (void)showBusy:(NSString *)message {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"请稍候" message:message preferredStyle:UIAlertControllerStyleAlert];
    UIActivityIndicatorView *v=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium]; v.translatesAutoresizingMaskIntoConstraints=NO; [v startAnimating]; [a.view addSubview:v];
    [NSLayoutConstraint activateConstraints:@[[v.centerXAnchor constraintEqualToAnchor:a.view.centerXAnchor],[v.bottomAnchor constraintEqualToAnchor:a.view.bottomAnchor constant:-24]]];
    objc_setAssociatedObject(self,@selector(hideBusy),a,OBJC_ASSOCIATION_RETAIN_NONATOMIC); [[self visiblePresenter] presentViewController:a animated:YES completion:nil];
}
- (void)hideBusy { UIAlertController *a=objc_getAssociatedObject(self,@selector(hideBusy)); if(a.presentingViewController)[a dismissViewControllerAnimated:NO completion:nil]; }
@end