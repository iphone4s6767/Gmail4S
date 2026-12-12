#import "GMAppDelegate.h"
#import "GMStyle.h"
#import "GMStrings.h"
#import "GMAccount.h"
#import "GMLogin.h"
#import "GMInbox.h"
#import "GMMessage.h"

static GMAppDelegate *gApp;

static UINavigationController *MakeNav(UIViewController *root) {
	UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:root];
	nav.navigationBarHidden = YES;
	return nav;
}

void GMShowLogin(void) {
	GMLogin *login = [[GMLogin alloc] init];
	login.onLogin = ^{ GMShowInbox(); };
	gApp.window.rootViewController = MakeNav(login);
}

void GMShowInbox(void) {
	GMMailbox *inbox = [[GMMailbox alloc] init];
	inbox.key = @"inbox"; inbox.path = @"INBOX";
	GMInbox *vc = [[GMInbox alloc] initWithBox:inbox title:GMT(@"allInboxes")];
	gApp.window.rootViewController = MakeNav(vc);
}

@implementation GMAppDelegate

- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)opts {
	gApp = self;
	self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
	self.window.backgroundColor = GMBg();
	if ([GMAccount shared].loggedIn) GMShowInbox();
	else GMShowLogin();
	[self.window makeKeyAndVisible];
	[self showSplash];
	return YES;
}

// White launch splash with the 4S logo, held ~1.5s then faded out.
- (void)showSplash {
	UIView *cover = [[UIView alloc] initWithFrame:self.window.bounds];
	cover.backgroundColor = [UIColor whiteColor];
	cover.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	UIImage *logo = [UIImage imageNamed:@"logo_4s"];
	UIImageView *iv = [[UIImageView alloc] initWithImage:logo];
	iv.contentMode = UIViewContentModeScaleAspectFit;
	CGFloat s = 96;
	CGFloat ar = (logo && logo.size.width > 0) ? (logo.size.height / logo.size.width) : 0.82;
	iv.frame = CGRectMake(0, 0, s, s * ar);
	iv.center = CGPointMake(cover.bounds.size.width / 2, cover.bounds.size.height / 2);
	iv.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin |
	                      UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
	[cover addSubview:iv];
	[self.window addSubview:cover];
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		[UIView animateWithDuration:0.35 animations:^{ cover.alpha = 0; } completion:^(BOOL f){ [cover removeFromSuperview]; }];
	});
}

@end
