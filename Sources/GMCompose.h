#import "GMScreen.h"
#import "GMMessage.h"

// Compose screen in the mock-up style: X / send / more bar, To, From, Subject,
// body. Sends over SMTP and saves a copy to Sent.
@interface GMCompose : GMScreen <UITextFieldDelegate, UITextViewDelegate>
- (instancetype)initReplyTo:(GMMessage *)m forward:(BOOL)forward;
@end
