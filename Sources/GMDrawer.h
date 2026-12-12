#import <UIKit/UIKit.h>
#import "GMMessage.h"

// Slide-over navigation list (All inboxes, categories, folders), glass styled.
@interface GMDrawerView : UIView
- (instancetype)initWithFrame:(CGRect)frame currentKey:(NSString *)key;
@property (nonatomic, copy) void (^onSelect)(GMMailbox *box, NSString *title);
@property (nonatomic, copy) void (^onSettings)(void);
@end
