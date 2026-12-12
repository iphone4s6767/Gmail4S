#import "GMScreen.h"
#import "GMMessage.h"

// Reading one message: header card (sender, subject, date) + body, with a top
// action bar (back, archive/delete, star, reply, more).
@interface GMRead : GMScreen
- (instancetype)initWithMessage:(GMMessage *)m box:(GMMailbox *)box;
@end
