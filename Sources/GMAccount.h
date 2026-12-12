#import <Foundation/Foundation.h>

// Stores one mailbox login (email + app password) in the Keychain, with a file
// fallback. Defaults to Gmail's IMAP/SMTP hosts; other providers inferred from
// the domain so the same client works for Yandex/Mail.ru/Outlook if wanted.
@interface GMAccount : NSObject
+ (instancetype)shared;

@property (nonatomic, readonly) BOOL loggedIn;
@property (nonatomic, copy, readonly) NSString *email;
@property (nonatomic, copy, readonly) NSString *password;   // app password
@property (nonatomic, copy, readonly) NSString *imapHost;
@property (nonatomic, assign, readonly) int imapPort;
@property (nonatomic, copy, readonly) NSString *smtpHost;
@property (nonatomic, assign, readonly) int smtpPort;
@property (nonatomic, copy, readonly) NSString *displayName;

- (void)setEmail:(NSString *)email password:(NSString *)password;
- (void)signOut;
@end
