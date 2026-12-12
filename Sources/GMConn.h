#import <Foundation/Foundation.h>

// Blocking TLS line connection (IMAP/SMTP) over CFStream, used from a background
// queue. Polling I/O so it needs no run loop. All methods return NO/nil on
// timeout or error and set `lastError`.
@interface GMConn : NSObject
@property (nonatomic, copy, readonly) NSString *lastError;
- (BOOL)connectHost:(NSString *)host port:(int)port tls:(BOOL)tls;   // tls=YES: implicit TLS
- (BOOL)startTLS;                                                    // upgrade a plain connection
- (BOOL)writeString:(NSString *)s;                                  // appends nothing; include CRLF
- (NSString *)readLine;                                             // one CRLF-terminated line (without CRLF)
- (NSData *)readBytes:(NSUInteger)n;                                // exactly n bytes
- (void)close;
@end
