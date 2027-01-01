#import <UIKit/UIKit.h>

@interface ChouXiangPaiHomeController : UITableViewController
@end

@interface ChouXiangPaiAppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@end

@implementation ChouXiangPaiAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    ChouXiangPaiHomeController *home=[[ChouXiangPaiHomeController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *navigation=[[UINavigationController alloc] initWithRootViewController:home];
    self.window.rootViewController=navigation;
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc,char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc,argv,nil,NSStringFromClass(ChouXiangPaiAppDelegate.class));
    }
}