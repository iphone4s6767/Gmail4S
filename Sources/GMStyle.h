#import <UIKit/UIKit.h>

// "Liquid glass" look from the owner's mock-ups, drawn with Core Graphics so it
// is identical on iOS 6-10 (real UIVisualEffect blur is iOS 8+, so glass panels
// are approximated: translucent white + hairline border + top sheen over the
// light frosted background).

#define GMHex(h) [UIColor colorWithRed:((((h) >> 16) & 0xFF) / 255.0) green:((((h) >> 8) & 0xFF) / 255.0) blue:(((h) & 0xFF) / 255.0) alpha:1.0]

extern NSString *const GMStyleDidChangeNotification;

BOOL GMIsIOS7(void);
CGFloat GMTopInset(void);          // status bar height drawn under (20 on iOS7+, 0 on iOS6)

UIColor *GMBg(void);               // frosted background
UIColor *GMInk(void);              // primary text
UIColor *GMSub(void);              // secondary grey text
UIColor *GMBlue(void);             // #4285F4
UIColor *GMRed(void);
UIColor *GMGreen(void);
UIColor *GMYellow(void);
UIColor *GMHairline(void);

UIFont *GMFont(CGFloat size);
UIFont *GMMedium(CGFloat size);
UIFont *GMBold(CGFloat size);

typedef NS_ENUM(NSInteger, GMGlass) {
	GMGlassClear,    // frosted white pill/card
	GMGlassBlue,     // glossy blue (primary button)
	GMGlassGrey,     // light grey glass
	GMGlassPink,     // selected row tint
};

@interface GMStyle : NSObject
// Frosted background image for a whole screen (subtle gradient + sheen).
+ (UIImage *)backgroundForSize:(CGSize)size;
// Stretchable rounded glass panel/pill/button.
+ (UIImage *)glass:(GMGlass)glass radius:(CGFloat)radius height:(CGFloat)height pressed:(BOOL)pressed;
// Circular avatar: a coloured disc with an uppercase initial (Gmail style).
+ (UIImage *)avatar:(NSString *)name diameter:(CGFloat)d;
// Async: a circular sender picture from the domain's favicon (nil if none/generic provider).
+ (void)faviconForEmail:(NSString *)email diameter:(CGFloat)d completion:(void (^)(UIImage *))done;
// Small red "99+" style count bubble, sized to fit.
+ (UIImage *)badge:(NSString *)text color:(UIColor *)color;
@end

// A translucent glass panel (rounded). Put content as subviews.
@interface GMGlassView : UIView
- (instancetype)initWithGlass:(GMGlass)glass radius:(CGFloat)radius;
@property (nonatomic, assign) CGFloat radius;
@property (nonatomic, assign) GMGlass glass;
@end

// Glossy button (clear / blue / grey glass) with a title; optional RU subtitle
// under an EN title (bilingual, as on the sign-in mock-up).
UIButton *GMButton(NSString *title, NSString *subtitle, GMGlass glass, CGFloat height, id target, SEL action);

// A colour for a sender, stable from the name (Gmail-like avatar palette).
UIColor *GMAvatarColor(NSString *name);
