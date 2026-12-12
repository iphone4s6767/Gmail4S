#import <Foundation/Foundation.h>

// Builds an RFC822 message (UTF-8, base64 body) and sends it over SMTPS.
NSData *GMBuildMessage(NSString *fromEmail, NSString *fromName, NSString *to, NSString *cc, NSString *subject, NSString *body);

@interface GMSmtp : NSObject
// Sends `raw` to the recipients; completion on the main thread.
+ (void)sendRaw:(NSData *)raw recipients:(NSArray *)recipients completion:(void (^)(BOOL ok, NSString *err))done;
@end
