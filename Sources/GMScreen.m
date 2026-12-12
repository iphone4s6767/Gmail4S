#import "GMScreen.h"
#import "GMStrings.h"
#import <objc/runtime.h>

UINavigationController *GMNav(void) {
	UIViewController *root = [[UIApplication sharedApplication] keyWindow].rootViewController;
	if ([root isKindOfClass:[UINavigationController class]]) return (UINavigationController *)root;
	return root.navigationController;
}
void GMPush(UIViewController *vc) { [GMNav() pushViewController:vc animated:YES]; }

void GMAlert(NSString *title, NSString *message) {
	UIAlertView *a = [[UIAlertView alloc] initWithTitle:title message:message delegate:nil cancelButtonTitle:GMT(@"ok") otherButtonTitles:nil];
	[a show];
}

@interface GMAlertProxy : NSObject <UIAlertViewDelegate>
@property (nonatomic, copy) void (^yes)(void);
@end
@implementation GMAlertProxy
- (void)alertView:(UIAlertView *)a didDismissWithButtonIndex:(NSInteger)i {
	if (i != a.cancelButtonIndex && self.yes) self.yes();
	objc_setAssociatedObject(a, "p", nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
@end
void GMConfirm(NSString *message, NSString *button, void (^yes)(void)) {
	GMAlertProxy *p = [[GMAlertProxy alloc] init]; p.yes = yes;
	UIAlertView *a = [[UIAlertView alloc] initWithTitle:nil message:message delegate:p cancelButtonTitle:GMT(@"cancel") otherButtonTitles:button, nil];
	objc_setAssociatedObject(a, "p", p, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
	[a show];
}

void GMToast(UIView *host, NSString *text) {
	GMGlassView *g = [[GMGlassView alloc] initWithGlass:GMGlassGrey radius:18];
	UILabel *l = [[UILabel alloc] init];
	l.text = text; l.font = GMMedium(15); l.textColor = GMInk(); l.backgroundColor = [UIColor clearColor]; l.textAlignment = NSTextAlignmentCenter;
	[l sizeToFit];
	CGFloat w = MIN(host.bounds.size.width - 60, l.bounds.size.width + 44), h = 40;
	g.frame = CGRectMake((host.bounds.size.width - w) / 2, host.bounds.size.height - 120, w, h);
	g.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
	l.frame = g.bounds; l.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[g addSubview:l];
	g.alpha = 0;
	[host addSubview:g];
	[UIView animateWithDuration:0.2 animations:^{ g.alpha = 1; } completion:^(BOOL f) {
		[UIView animateWithDuration:0.3 delay:1.3 options:0 animations:^{ g.alpha = 0; } completion:^(BOOL f2) { [g removeFromSuperview]; }];
	}];
}

UIButton *GMIconButton(NSString *glyph, CGFloat size, id target, SEL action) {
	UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
	b.frame = CGRectMake(0, 0, size, size);
	[b setBackgroundImage:[GMStyle glass:GMGlassClear radius:size / 2 height:size pressed:NO] forState:UIControlStateNormal];
	[b setBackgroundImage:[GMStyle glass:GMGlassClear radius:size / 2 height:size pressed:YES] forState:UIControlStateHighlighted];
	[b setTitle:glyph forState:UIControlStateNormal];
	[b setTitleColor:GMInk() forState:UIControlStateNormal];
	b.titleLabel.font = GMFont(size * 0.5);
	if (target && action) [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
	return b;
}

@implementation GMScreen {
	UIImageView *_bg;
}

- (instancetype)initWithNibName:(NSString *)n bundle:(NSBundle *)b {
	if ((self = [super initWithNibName:n bundle:b])) {
		if ([self respondsToSelector:@selector(setAutomaticallyAdjustsScrollViewInsets:)]) self.automaticallyAdjustsScrollViewInsets = NO;
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadTexts) name:GMLanguageDidChangeNotification object:nil];
	}
	return self;
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (UIColor *)backgroundColor { return GMBg(); }

- (void)loadView {
	CGRect fr = GMIsIOS7() ? [[UIScreen mainScreen] bounds] : [[UIScreen mainScreen] applicationFrame];
	UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, fr.size.width, fr.size.height)];
	v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	v.backgroundColor = [self backgroundColor];
	_bg = [[UIImageView alloc] initWithFrame:v.bounds];
	_bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	_bg.image = [GMStyle backgroundForSize:v.bounds.size];
	[v addSubview:_bg];
	_body = [[UIView alloc] initWithFrame:v.bounds];
	_body.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	_body.backgroundColor = [UIColor clearColor];
	[v addSubview:_body];
	self.view = v;
}

- (void)viewWillLayoutSubviews {
	[super viewWillLayoutSubviews];
	if (!CGSizeEqualToSize(_bg.image.size, self.view.bounds.size)) _bg.image = [GMStyle backgroundForSize:self.view.bounds.size];
}

- (void)reloadTexts {}
@end
