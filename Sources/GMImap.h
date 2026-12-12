#import <Foundation/Foundation.h>
#import "GMMessage.h"

// Minimal IMAP client for Gmail (and similar). One persistent TLS connection on
// a serial queue; completions run on the main thread. Enough for a mail client:
// list folders, page messages, open a message, star, mark read, delete, send-copy.
@interface GMImap : NSObject
+ (instancetype)shared;

- (void)login:(void (^)(BOOL ok, NSString *err))done;
- (void)mailboxes:(void (^)(NSArray *boxes))done;      // GMMailbox list (standard folders)
// box.path = folder to SELECT; box.key sets a Gmail category search when relevant.
- (void)messagesInBox:(GMMailbox *)box offset:(NSInteger)offset limit:(NSInteger)limit
	completion:(void (^)(NSArray *msgs, NSInteger total, NSString *err))done;
- (void)openBody:(GMMessage *)m box:(GMMailbox *)box completion:(void (^)(BOOL ok))done;
- (void)setStarred:(BOOL)star message:(GMMessage *)m box:(GMMailbox *)box done:(void (^)(BOOL ok))done;
- (void)setSeen:(BOOL)seen message:(GMMessage *)m box:(GMMailbox *)box done:(void (^)(BOOL ok))done;
- (void)deleteMessage:(GMMessage *)m box:(GMMailbox *)box done:(void (^)(BOOL ok))done;
- (void)appendSent:(NSData *)raw done:(void (^)(BOOL ok))done;
- (void)disconnect;
@end
