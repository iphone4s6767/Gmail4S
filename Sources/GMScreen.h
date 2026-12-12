#import <UIKit/UIKit.h>
#import "GMStyle.h"

// Base screen: frosted background, a `body` area, and helpers.
@interface GMScreen : UIViewController
@property (nonatomic, readonly) UIView *body;
- (UIColor *)backgroundColor;
- (void)reloadTexts;
@end

void GMPush(UIViewController *vc);
UINavigationController *GMNav(void);
void GMAlert(NSString *title, NSString *message);
void GMConfirm(NSString *message, NSString *button, void (^yes)(void));
void GMToast(UIView *host, NSString *text);
UIButton *GMIconButton(NSString *glyph, CGFloat size, id target, SEL action);   // text-glyph round glass button

// Root navigation (defined in GMAppDelegate.m).
void GMShowLogin(void);
void GMShowInbox(void);
