#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <WebKit/WebKit.h>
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

@interface XPGitHubWebUploadController : UIViewController <WKNavigationDelegate>
@property(nonatomic,strong) WKWebView *webView;
@property(nonatomic,strong) UIProgressView *progressView;
- (instancetype)initWithDirectory:(NSString *)directory;
@end

@implementation XPGitHubWebUploadController
- (instancetype)initWithDirectory:(NSString *)directory {
    if ((self=[super init])) {
        self.title=@"GitHub 网页上传";
        NSString *encoded=[directory stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
        NSURL *url=[NSURL URLWithString:[NSString stringWithFormat:@"https://github.com/oliixwxiilo/oliixwxiilo.github.io/upload/main/%@",encoded?:@""]];
        self.webView=[[WKWebView alloc] initWithFrame:CGRectZero];
        self.webView.translatesAutoresizingMaskIntoConstraints=NO;
        self.webView.navigationDelegate=self;
        self.webView.allowsBackForwardNavigationGestures=YES;
        [self.view addSubview:self.webView];
        self.progressView=[[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        self.progressView.translatesAutoresizingMaskIntoConstraints=NO;
        [self.view addSubview:self.progressView];
        [NSLayoutConstraint activateConstraints:@[
            [self.progressView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
            [self.progressView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
            [self.progressView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
            [self.webView.topAnchor constraintEqualToAnchor:self.progressView.bottomAnchor],
            [self.webView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
            [self.webView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
            [self.webView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
        ]];
        [self.webView addObserver:self forKeyPath:@"estimatedProgress" options:NSKeyValueObservingOptionNew context:nil];
        if(url) [self.webView loadRequest:[NSURLRequest requestWithURL:url]];
        self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"arrow.clockwise"] style:UIBarButtonItemStylePlain target:self action:@selector(reloadPage)];
        self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"关闭" style:UIBarButtonItemStylePlain target:self action:@selector(closePage)];
    }
    return self;
}
- (void)dealloc {
    @try { [self.webView removeObserver:self forKeyPath:@"estimatedProgress"]; } @catch (__unused NSException *e) {}
}
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey,id> *)change context:(void *)context {
    if(object==self.webView && [keyPath isEqual:@"estimatedProgress"]) {
        self.progressView.progress=self.webView.estimatedProgress;
        self.progressView.hidden=self.webView.estimatedProgress>=1.0;
    } else [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}
- (void)reloadPage { [self.webView reload]; }
- (void)closePage { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(WKNavigation *)navigation { self.progressView.hidden=NO; self.progressView.progress=0.05; }
- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation { self.progressView.progress=1.0; self.progressView.hidden=YES; }
- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error { self.progressView.hidden=YES; }
- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error { self.progressView.hidden=YES; }
@end

@interface ChouXiangPaiHomeController : UITableViewController <UIDocumentPickerDelegate>
@property(nonatomic,strong) NSString *uploadDirectory;
@property(nonatomic,strong) NSString *selectedMetadataPath;
@property(nonatomic,strong) NSString *selectedMetadataSHA;
@property(nonatomic,strong) NSString *browsePath;
@property(nonatomic,weak) UIViewController *activePresenter;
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
    self.uploadDirectory=[@[@"png",@"jpg",@"jpeg",@"webp"] containsObject:url.pathExtension.lowercaseString]?@"assets/icons":@"pool/main";
    [self continueWithPickedDocumentURL:url];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section==0?4:3; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section==0?@"GitHub 软件源":@"仓库内容与状态";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *identifier=@"XPHomeAction";
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:identifier];
    if(!cell) cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    NSArray *titles=@[@"连接设置 / Token",@"上传 DEB",@"GitHub 网页上传",@"上传图片到 assets/icons",@"文件浏览 / 图片预览 / 替换 / 删除",@"Metadata 管理 / 新建 / 编辑",@"查看最近构建状态"];
    NSArray *details=@[@"配置 GitHub Fine-grained PAT 并测试连接",@"单个文件使用丑象派上传；多个文件使用 GitHub 网页上传",@"在 App 内打开 GitHub 官方网页，支持多文件选择和提交",@"单个图片使用丑象派上传；多个图片使用 GitHub 网页上传",@"浏览仓库文件，支持预览、替换和删除",@"维护软件包 Metadata 与高级 JSON",@"查看 GitHub Actions 最近一次构建"];
    NSArray *symbols=@[@"key.horizontal",@"shippingbox",@"safari",@"photo",@"folder",@"doc.text.magnifyingglass",@"hammer"];
    NSInteger index=indexPath.section==0?indexPath.row:4+indexPath.row;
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
    NSInteger index=indexPath.section==0?indexPath.row:4+indexPath.row;
    switch(index) {
        case 0: [self configureRepository:nil]; break;
        case 1: [self chooseDeb:nil]; break;
        case 2: [self openGitHubWebUpload:nil]; break;
        case 3: [self chooseIcon:nil]; break;
        case 4: [self browseRepository:nil]; break;
        case 5: [self manageMetadata:nil]; break;
        case 6: [self checkBuildStatus:nil]; break;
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
- (void)chooseDeb:(id)specifier {
    UIAlertController *choice=[UIAlertController alertControllerWithTitle:@"上传 DEB" message:@"单个文件由丑象派直接上传；多个文件请使用 GitHub 网页上传。" preferredStyle:UIAlertControllerStyleActionSheet];
    [choice addAction:[UIAlertAction actionWithTitle:@"选择单个文件（丑象派上传）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){ self.uploadDirectory=@"pool/main"; [self presentPickerForTypes:@[UTTypeItem]]; }]];
    [choice addAction:[UIAlertAction actionWithTitle:@"上传多个文件（GitHub 网页）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){ [self openGitHubWebUpload:nil]; }]];
    [choice addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController *pop=choice.popoverPresentationController; pop.sourceView=self.view; pop.sourceRect=CGRectMake(self.view.bounds.size.width/2,self.view.bounds.size.height/2,1,1);
    [[self visiblePresenter] presentViewController:choice animated:YES completion:nil];
}
- (void)chooseIcon:(id)specifier {
    UIAlertController *choice=[UIAlertController alertControllerWithTitle:@"上传图片" message:@"单张图片由丑象派直接上传；多张图片请使用 GitHub 网页上传。" preferredStyle:UIAlertControllerStyleActionSheet];
    [choice addAction:[UIAlertAction actionWithTitle:@"选择单张图片（丑象派上传）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){ self.uploadDirectory=@"assets/icons"; [self presentPickerForTypes:@[UTTypeImage]]; }]];
    [choice addAction:[UIAlertAction actionWithTitle:@"上传多张图片（GitHub 网页）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){ self.uploadDirectory=@"assets/icons"; [self presentGitHubWebUploadForDirectory:@"assets/icons"]; }]];
    [choice addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController *pop=choice.popoverPresentationController; pop.sourceView=self.view; pop.sourceRect=CGRectMake(self.view.bounds.size.width/2,self.view.bounds.size.height/2,1,1);
    [[self visiblePresenter] presentViewController:choice animated:YES completion:nil];
}
- (void)openGitHubWebUpload:(id)sender {
    UIAlertController *choice=[UIAlertController alertControllerWithTitle:@"GitHub 网页上传" message:@"将在丑象派内部打开 GitHub 官方网页。首次使用需要在此页面登录 GitHub；登录状态由 WKWebView 保存，与 Safari 登录状态分开。上传和提交由 GitHub 网页完成。请选择目标目录。" preferredStyle:UIAlertControllerStyleActionSheet];
    [choice addAction:[UIAlertAction actionWithTitle:@"pool/main（当前版本）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){ [self presentGitHubWebUploadForDirectory:@"pool/main"]; }]];
    [choice addAction:[UIAlertAction actionWithTitle:@"pool/old（历史版本）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){ [self promptGitHubWebOldDirectory]; }]];
    [choice addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    UIPopoverPresentationController *pop=choice.popoverPresentationController;
    pop.sourceView=self.view;
    pop.sourceRect=CGRectMake(self.view.bounds.size.width/2,self.view.bounds.size.height/2,1,1);
    [[self visiblePresenter] presentViewController:choice animated:YES completion:nil];
}
- (void)promptGitHubWebOldDirectory {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"历史版本目录" message:@"请输入插件名称，网页将打开 pool/old/插件名称/ 上传页面。" preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.placeholder=@"插件名称"; }];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"继续" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
        NSString *folder=[(a.textFields.firstObject.text?:@"") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if(!folder.length || [folder containsString:@"/"] || [folder containsString:@".."] || [folder isEqual:@"."]) { [self showMessage:@"目录名称无效" message:@"请输入不含斜杠或路径符号的插件目录名称。"]; return; }
        [self presentGitHubWebUploadForDirectory:[NSString stringWithFormat:@"pool/old/%@",folder]];
    }]];
    [[self visiblePresenter] presentViewController:a animated:YES completion:nil];
}
- (void)presentGitHubWebUploadForDirectory:(NSString *)directory {
    XPGitHubWebUploadController *web=[[XPGitHubWebUploadController alloc] initWithDirectory:directory];
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:web];
    nav.modalPresentationStyle=UIModalPresentationFullScreen;
    [[self visiblePresenter] presentViewController:nav animated:YES completion:nil];
}
- (void)presentPickerForTypes:(NSArray<UTType *> *)types {
    UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:NO];
    picker.delegate=self;
    picker.allowsMultipleSelection=NO;
    picker.modalPresentationStyle=UIModalPresentationFullScreen;
    [self presentDocumentPicker:picker];
}
- (void)presentDocumentPicker:(UIDocumentPickerViewController *)picker {
    [[self visiblePresenter] presentViewController:picker animated:YES completion:nil];
}
- (void)continueWithPickedDocumentURL:(NSURL *)url {
    if(!url) {
        [self showMessage:@"未选择文件" message:@"文件选择器没有返回可用的文件地址，请重新选择。"];
        return;
    }
    [self handlePickedDocumentURL:url securityScopeStarted:NO];
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if(urls.count>1) {
        // Multi-file transfers are intentionally handled by GitHub's web uploader.
        if([self.uploadDirectory isEqual:@"assets/icons"]) [self presentGitHubWebUploadForDirectory:@"assets/icons"];
        else [self openGitHubWebUpload:nil];
        return;
    }
    [self continueWithPickedDocumentURL:urls.firstObject];
}
- (BOOL)takeBatchSecurityScopeForURL:(NSURL *)url {
    NSMutableDictionary *scopes=objc_getAssociatedObject(self,@selector(handlePickedDocumentURLs:));
    NSString *key=url.absoluteString?:url.path;
    BOOL started=[scopes[key] boolValue];
    if(started) scopes[key]=@NO;
    return started;
}
- (void)finishBatchSecurityScopesForURLs:(NSArray<NSURL *> *)urls {
    NSMutableDictionary *scopes=objc_getAssociatedObject(self,@selector(handlePickedDocumentURLs:));
    for(NSURL *url in urls) {
        NSString *key=url.absoluteString?:url.path;
        if([scopes[key] boolValue]) [url stopAccessingSecurityScopedResource];
    }
    objc_setAssociatedObject(self,@selector(handlePickedDocumentURLs:),nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentAtURL:(NSURL *)url {
    [self continueWithPickedDocumentURL:url];
}
- (void)handlePickedDocumentURLs:(NSArray<NSURL *> *)urls {
    if(!urls.count) return;
    if([self.uploadDirectory isEqual:@"pool/main"]) {
        UIAlertController *choice=[UIAlertController alertControllerWithTitle:@"批量上传 DEB" message:[NSString stringWithFormat:@"已选择 %lu 个文件。请选择上传目录。",(unsigned long)urls.count] preferredStyle:UIAlertControllerStyleActionSheet];
        [choice addAction:[UIAlertAction actionWithTitle:@"上传到 pool/main（当前版本）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){
            [self confirmBatchUploadURLs:urls destinationDirectory:@"pool/main" message:@"批量发布软件包"];
        }]];
        [choice addAction:[UIAlertAction actionWithTitle:@"上传到 pool/old（历史版本）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){
            [self promptBatchOldDirectoryForURLs:urls];
        }]];
        [choice addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a){ [self finishBatchSecurityScopesForURLs:urls]; }]];
        UIPopoverPresentationController *pop=choice.popoverPresentationController;
        pop.sourceView=self.view;
        pop.sourceRect=CGRectMake(self.view.bounds.size.width/2,self.view.bounds.size.height/2,1,1);
        [[self visiblePresenter] presentViewController:choice animated:YES completion:nil];
    } else {
        [self confirmBatchUploadURLs:urls destinationDirectory:self.uploadDirectory?:@"assets/icons" message:@"批量更新软件源图标"];
    }
}
- (void)promptBatchOldDirectoryForURLs:(NSArray<NSURL *> *)urls {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"历史版本目录" message:@"请输入插件名称目录，所选文件会依次上传到 pool/old/插件名称/。" preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.placeholder=@"插件名称"; }];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x){ [self finishBatchSecurityScopesForURLs:urls]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"继续" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
        NSString *folder=[a.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if(!folder.length || [folder containsString:@"/"] || [folder containsString:@".."] || [folder isEqualToString:@"."]) {
            [self finishBatchSecurityScopesForURLs:urls];
            [self showMessage:@"目录名称无效" message:@"请输入不含斜杠或路径符号的插件目录名称。"];
            return;
        }
        NSString *directory=[NSString stringWithFormat:@"pool/old/%@",folder];
        [self confirmBatchUploadURLs:urls destinationDirectory:directory message:@"批量归档历史版本 DEB"];
    }]];
    [[self visiblePresenter] presentViewController:a animated:YES completion:nil];
}
- (void)confirmBatchUploadURLs:(NSArray<NSURL *> *)urls destinationDirectory:(NSString *)directory message:(NSString *)message {
    NSMutableArray *names=[NSMutableArray array];
    NSUInteger shown=MIN(urls.count,8);
    for(NSUInteger i=0;i<shown;i++) [names addObject:urls[i].lastPathComponent?:@"未命名文件"];
    NSString *list=[names componentsJoinedByString:@"\n"];
    if(urls.count>shown) list=[list stringByAppendingFormat:@"\n另有 %lu 个文件",(unsigned long)(urls.count-shown)];
    NSString *detail=[NSString stringWithFormat:@"共 %lu 个文件\n目标目录：%@\n\n%@\n\n先读取并暂存全部文件，检查目标路径后，最后只创建一个 Commit、更新一次分支。已存在的同名文件会跳过，不会覆盖。",(unsigned long)urls.count,directory,list];
    UIAlertController *confirm=[UIAlertController alertControllerWithTitle:@"确认批量暂存" message:detail preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x){ [self finishBatchSecurityScopesForURLs:urls]; }]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"开始暂存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
        NSMutableArray *items=[NSMutableArray array];
        NSMutableArray *failures=[NSMutableArray array];
        [self prepareBatchURLs:urls index:0 destinationDirectory:directory items:items failures:failures message:message];
    }]];
    [[self visiblePresenter] presentViewController:confirm animated:YES completion:nil];
}
- (void)prepareBatchURLs:(NSArray<NSURL *> *)urls index:(NSUInteger)index destinationDirectory:(NSString *)directory items:(NSMutableArray<NSDictionary *> *)items failures:(NSMutableArray<NSString *> *)failures message:(NSString *)message {
    if(index>=urls.count) {
        [self finishBatchSecurityScopesForURLs:urls];
        if(!items.count) {
            [self showMessage:@"没有可提交的文件" message:[failures componentsJoinedByString:@"\n"]];
            return;
        }
        [self presentBatchStagingReviewForItems:items failures:failures totalCount:urls.count message:message directory:directory];
        return;
    }
    NSURL *url=urls[index];
    NSString *name=url.lastPathComponent.length?url.lastPathComponent:@"未命名文件";
    NSString *ext=url.pathExtension.lowercaseString;
    if([directory isEqual:@"assets/icons"] && ![@[@"png",@"jpg",@"jpeg",@"webp"] containsObject:ext]) {
        BOOL skippedScope=[self takeBatchSecurityScopeForURL:url];
        if(skippedScope) [url stopAccessingSecurityScopedResource];
        [failures addObject:[NSString stringWithFormat:@"失败：%@（图片格式不支持）",name]];
        [self prepareBatchURLs:urls index:index+1 destinationDirectory:directory items:items failures:failures message:message];
        return;
    }
    [self showBusy:[NSString stringWithFormat:@"正在读取第 %lu/%lu 个文件：%@",(unsigned long)(index+1),(unsigned long)urls.count,name]];
    BOOL scopeStarted=[self takeBatchSecurityScopeForURL:url];
    [self readPickedFileAtURL:url securityScopeStarted:scopeStarted completion:^(NSData *data,NSError *readError) {
        [self hideBusy];
        if(!data.length) {
            [failures addObject:[NSString stringWithFormat:@"失败：%@（读取失败：%@）",name,readError.localizedDescription?:@"无法读取文件"]];
        } else {
            NSString *target=[directory stringByAppendingPathComponent:name];
            [items addObject:@{@"name":name,@"path":target,@"data":data}];
        }
        [self prepareBatchURLs:urls index:index+1 destinationDirectory:directory items:items failures:failures message:message];
    }];
}
- (void)presentBatchStagingReviewForItems:(NSMutableArray<NSDictionary *> *)items failures:(NSMutableArray<NSString *> *)failures totalCount:(NSUInteger)totalCount message:(NSString *)message directory:(NSString *)directory {
    NSMutableArray *rows=[NSMutableArray array];
    for(NSUInteger i=0;i<items.count;i++) {
        NSDictionary *item=items[i];
        double size=[item[@"data"] length]/1048576.0;
        [rows addObject:[NSString stringWithFormat:@"%lu. %@  ·  %.2f MB\n%@",(unsigned long)(i+1),item[@"name"]?:@"未命名文件",size,item[@"path"]?:@""]];
    }
    NSString *detail=[NSString stringWithFormat:@"目标目录：%@\n待提交：%lu 个文件\n\n%@\n\n点选文件可将其移出本次提交。确认后所有文件只会产生一次 Git 提交。",(directory?:@""),(unsigned long)items.count,[rows componentsJoinedByString:@"\n\n"]];
    UIAlertController *review=[UIAlertController alertControllerWithTitle:@"提交前检查暂存清单" message:detail preferredStyle:UIAlertControllerStyleActionSheet];
    for(NSUInteger i=0;i<items.count;i++) {
        NSDictionary *item=items[i];
        NSString *name=item[@"name"]?:@"未命名文件";
        NSString *actionTitle=[NSString stringWithFormat:@"移除：%@",name];
        if(actionTitle.length>52) actionTitle=[[actionTitle substringToIndex:49] stringByAppendingString:@"…"];
        [review addAction:[UIAlertAction actionWithTitle:actionTitle style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            NSMutableArray *remaining=[items mutableCopy];
            NSDictionary *removed=remaining[i];
            [remaining removeObjectAtIndex:i];
            [failures addObject:[NSString stringWithFormat:@"已移除：%@（未提交）",removed[@"path"]?:name]];
            if(!remaining.count) {
                [self showMessage:@"暂存清单为空" message:@"所有文件均已移除，本次没有提交任何内容。"];
                return;
            }
            [self presentBatchStagingReviewForItems:remaining failures:failures totalCount:totalCount message:message directory:directory];
        }]];
    }
    [review addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [review addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"确认并一次性提交（%lu 个）",(unsigned long)items.count] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self commitBatchItems:items failures:failures totalCount:totalCount message:message];
    }]];
    UIPopoverPresentationController *pop=review.popoverPresentationController;
    pop.sourceView=self.view;
    pop.sourceRect=CGRectMake(self.view.bounds.size.width/2,self.view.bounds.size.height/2,1,1);
    [[self visiblePresenter] presentViewController:review animated:YES completion:nil];
}
- (void)commitBatchItems:(NSArray<NSDictionary *> *)items failures:(NSMutableArray<NSString *> *)failures totalCount:(NSUInteger)totalCount message:(NSString *)message {
    [self showBusy:[NSString stringWithFormat:@"正在暂存 %lu 个文件并一次性提交…",(unsigned long)items.count]];
    [[XPPRepoAPI shared] uploadBatchItems:items message:message completion:^(NSArray<NSDictionary *> *results,NSError *commitError) {
        [self hideBusy];
        NSUInteger succeeded=0;
        NSMutableArray *lines=[failures mutableCopy];
        for(NSDictionary *result in results) {
            NSString *path=result[@"path"]?:@"未知路径";
            if([result[@"success"] boolValue]) {
                succeeded++;
                [lines addObject:[NSString stringWithFormat:@"成功：%@",path]];
            } else {
                [lines addObject:[NSString stringWithFormat:@"失败：%@（%@）",path,result[@"error"]?:@"暂存失败"]];
            }
        }
        if(commitError) [lines addObject:[NSString stringWithFormat:@"提交失败：%@",commitError.localizedDescription?:@"未知错误"]];
        NSString *details=[lines componentsJoinedByString:@"\n"];
        NSString *title=succeeded==totalCount?@"批量上传完成":(succeeded?@"批量上传已结束（部分失败）":@"批量上传失败");
        NSString *summary=[NSString stringWithFormat:@"共 %lu 个，成功 %lu 个，失败 %lu 个。\n本批次只执行一次分支提交。\n\n%@",(unsigned long)totalCount,(unsigned long)succeeded,(unsigned long)(totalCount-succeeded),details];
        if(!commitError && succeeded && [self.activePresenter isKindOfClass:XPRepoBrowserController.class]) [(XPRepoBrowserController *)self.activePresenter reloadDirectory];
        [self showMessage:title message:summary];
    }];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    objc_setAssociatedObject(self,@selector(handleImportedCopyURL:),nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (void)readPickedFileAtURL:(NSURL *)url securityScopeStarted:(BOOL)access completion:(void (^)(NSData *data, NSError *error))completion {
    NSObject *finishLock=[NSObject new];
    __block BOOL didFinish=NO;
    void (^finish)(NSData *,NSError *)=^(NSData *data,NSError *error) {
        @synchronized(finishLock) {
            if(didFinish) return;
            didFinish=YES;
        }
        dispatch_async(dispatch_get_main_queue(),^{ if(completion) completion(data,error); });
    };
    // File Provider / iCloud coordination can occasionally never call its accessor.
    // Bound the wait so batch uploads can report the failed item and continue.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        NSError *timeout=[NSError errorWithDomain:@"ChouXiangPai.FileProvider" code:NSURLErrorTimedOut userInfo:@{NSLocalizedDescriptionKey:@"读取文件超时（35 秒）。请确认文件已下载到本机，或通过系统「文件」App 的共享菜单发送到丑象派，然后重试。"}];
        finish(nil,timeout);
    });
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        NSError *coordinationError=nil;
        __block NSError *readError=nil;
        __block NSData *data=nil;
        BOOL scopeGranted=access;
        if(!scopeGranted) scopeGranted=[url startAccessingSecurityScopedResource];
        if(!url.isFileURL) {
            readError=[NSError errorWithDomain:@"ChouXiangPai.FileProvider" code:1 userInfo:@{NSLocalizedDescriptionKey:@"文件提供者返回的不是本地文件地址。",NSURLErrorKey:url}];
        } else {
            NSFileCoordinator *coordinator=[[NSFileCoordinator alloc] initWithFilePresenter:nil];
            [coordinator coordinateReadingItemAtURL:url options:0 error:&coordinationError byAccessor:^(NSURL *coordinatedURL) {
                NSError *innerError=nil;
                NSData *readData=[NSData dataWithContentsOfURL:coordinatedURL options:NSDataReadingMappedIfSafe error:&innerError];
                if(readData.length) data=[readData copy];
                else if(innerError) readError=innerError;
            }];
            if(!data && !readError) readError=coordinationError;
        }
        if(scopeGranted) [url stopAccessingSecurityScopedResource];
        finish(data,readError);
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
    [self showBusy:@"正在读取文件…"];
    [self readPickedFileAtURL:url securityScopeStarted:securityScopeStarted completion:^(NSData *data,NSError *readError) {
        [self hideBusy];
        if(!data) {
            NSString *urlText=url.absoluteString.lowercaseString?:@"";
            BOOL isICloudFile=[urlText containsString:@"com~apple~clouddocs"] || [urlText containsString:@"mobile%20documents"] || [urlText containsString:@"mobile documents"];
            if(isICloudFile) {
                [self showMessage:@"iCloud 文件暂无法直接读取" message:@"请前往系统「文件」App，长按该文件并选择「共享」→「丑象派」上传；也可以先将文件保存到「我的 iPhone」，再返回丑象派选择上传。"];
            } else {
                [self showMessage:@"读取失败" message:readError.localizedDescription?:@"无法读取所选文件。"];
            }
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
    if([ext isEqualToString:@"deb"] && [path hasPrefix:@"pool/main/"]) {
        [a addAction:[UIAlertAction actionWithTitle:@"移动到历史版本（pool/old）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self promptMoveDebAtPath:path sha:sha];}]];
    }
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
    [self presentDocumentPicker:picker];
}
- (void)promptMoveDebAtPath:(NSString *)path sha:(NSString *)sha {
    NSString *destination=[@"pool/old" stringByAppendingPathComponent:path.lastPathComponent];
    [self confirmMoveRepositoryFileAtPath:path toPath:destination sha:sha];
}
- (void)confirmMoveRepositoryFileAtPath:(NSString *)path toPath:(NSString *)destination sha:(NSString *)sha {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"确认移动旧版本？" message:[NSString stringWithFormat:@"原位置：%@\n\n新位置：%@\n\n文件内容不会重新上传；移动成功后会从原目录移除，并在 GitHub 生成一次提交。",path,destination] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确认移动" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        [self showBusy:@"正在移动旧版本…"];
        [[XPPRepoAPI shared] moveFile:path toPath:destination sha:sha message:[NSString stringWithFormat:@"归档旧版本：%@",path.lastPathComponent] completion:^(NSError *error){
            [self hideBusy];
            if(!error && [self.activePresenter isKindOfClass:XPRepoBrowserController.class]) [(XPRepoBrowserController *)self.activePresenter reloadDirectory];
            [self showMessage:error?@"移动失败":@"移动成功" message:error.localizedDescription?:[NSString stringWithFormat:@"已移动到：%@",destination]];
        }];
    }]];
    [[self visiblePresenter] presentViewController:a animated:YES completion:nil];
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