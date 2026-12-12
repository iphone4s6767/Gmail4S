#import <Foundation/Foundation.h>

// One message in a list / thread.
@interface GMMessage : NSObject <NSCoding>
@property (nonatomic, assign) uint32_t uid;
@property (nonatomic, copy) NSString *fromName;
@property (nonatomic, copy) NSString *fromEmail;
@property (nonatomic, copy) NSString *toLine;
@property (nonatomic, copy) NSString *subject;
@property (nonatomic, copy) NSString *snippet;      // short preview
@property (nonatomic, copy) NSString *body;         // full text (plain), filled on open
@property (nonatomic, copy) NSString *bodyHTML;     // original HTML if any
@property (nonatomic, strong) NSDate *date;
@property (nonatomic, assign) BOOL unread;
@property (nonatomic, assign) BOOL starred;
@property (nonatomic, copy) NSString *messageID;
@end

// A mailbox/folder (Gmail label).
@interface GMMailbox : NSObject
@property (nonatomic, copy) NSString *path;         // IMAP name, e.g. "[Gmail]/Sent Mail"
@property (nonatomic, copy) NSString *key;          // inbox/sent/drafts/starred/... or custom
@property (nonatomic, copy) NSString *searchQuery;  // when set, box is a Gmail search over All Mail
@property (nonatomic, assign) NSInteger unreadCount;
@property (nonatomic, assign) NSInteger totalCount;
@end
