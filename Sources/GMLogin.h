#import "GMScreen.h"

// Sign-in in the liquid-glass style of the mock-up: glass Google G, bilingual
// labels, email then app-password. Connects over IMAP to verify.
@interface GMLogin : GMScreen <UITextFieldDelegate>
@property (nonatomic, copy) void (^onLogin)(void);
@end
