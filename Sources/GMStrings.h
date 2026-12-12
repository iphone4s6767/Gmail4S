#import <Foundation/Foundation.h>

// Interface language. The sign-in screen shows EN + RU together (as in the
// mock-up); elsewhere one language is used, switchable with the bottom selector.
extern NSString *const GMLanguageDidChangeNotification;

NSString *GMT(NSString *key);       // current language
NSString *GMTen(NSString *key);     // always English (for the bilingual sign-in)
NSString *GMTru(NSString *key);     // always Russian

@interface GMLang : NSObject
+ (NSString *)current;              // "en" or "ru"
+ (void)setCurrent:(NSString *)code;
+ (NSString *)displayName;          // "English (US)" etc.
@end
