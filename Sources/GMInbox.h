#import "GMScreen.h"
#import "GMMessage.h"

// A mailbox list: glass search bar, message rows, compose, bottom bar. The same
// screen is used for every folder/label; the drawer swaps the box.
@interface GMInbox : GMScreen <UITableViewDataSource, UITableViewDelegate>
- (instancetype)initWithBox:(GMMailbox *)box title:(NSString *)title;
- (instancetype)initSearch;
@end
