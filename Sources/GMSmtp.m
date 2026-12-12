#import "GMSmtp.h"
#import "GMConn.h"
#import "GMAccount.h"

static NSString *B64(NSData *d) {
	if ([d respondsToSelector:@selector(base64EncodedStringWithOptions:)]) return [d base64EncodedStringWithOptions:0];
	static const char *t = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
	const uint8_t *b = d.bytes; NSUInteger n = d.length;
	NSMutableString *s = [NSMutableString string];
	for (NSUInteger i = 0; i < n; i += 3) {
		unsigned v = (unsigned)b[i] << 16 | (i + 1 < n ? (unsigned)b[i + 1] << 8 : 0) | (i + 2 < n ? b[i + 2] : 0);
		char q[5] = { t[(v >> 18) & 63], t[(v >> 12) & 63], i + 1 < n ? t[(v >> 6) & 63] : '=', i + 2 < n ? t[v & 63] : '=', 0 };
		[s appendString:[NSString stringWithUTF8String:q]];
	}
	return s;
}
static NSString *B64Str(NSString *s) { return B64([s dataUsingEncoding:NSUTF8StringEncoding]); }

// =?UTF-8?B?..?= for non-ASCII header values (subject, display name).
static NSString *EncodeHeader(NSString *s) {
	if (![s canBeConvertedToEncoding:NSASCIIStringEncoding]) return [NSString stringWithFormat:@"=?UTF-8?B?%@?=", B64Str(s)];
	return s;
}

NSData *GMBuildMessage(NSString *fromEmail, NSString *fromName, NSString *to, NSString *cc, NSString *subject, NSString *body) {
	NSDateFormatter *df = [[NSDateFormatter alloc] init];
	df.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
	df.dateFormat = @"EEE, dd MMM yyyy HH:mm:ss Z";
	NSString *date = [df stringFromDate:[NSDate date]];
	NSString *mid = [NSString stringWithFormat:@"<%@.%u@%@>", [[NSProcessInfo processInfo] globallyUniqueString], arc4random(), [fromEmail componentsSeparatedByString:@"@"].lastObject ?: @"mail"];
	NSString *fromHeader = fromName.length ? [NSString stringWithFormat:@"%@ <%@>", EncodeHeader(fromName), fromEmail] : fromEmail;
	NSMutableString *h = [NSMutableString string];
	[h appendFormat:@"From: %@\r\n", fromHeader];
	[h appendFormat:@"To: %@\r\n", to ?: @""];
	if (cc.length) [h appendFormat:@"Cc: %@\r\n", cc];
	[h appendFormat:@"Subject: %@\r\n", EncodeHeader(subject ?: @"")];
	[h appendFormat:@"Date: %@\r\n", date];
	[h appendFormat:@"Message-ID: %@\r\n", mid];
	[h appendString:@"MIME-Version: 1.0\r\n"];
	[h appendString:@"Content-Type: text/plain; charset=UTF-8\r\n"];
	[h appendString:@"Content-Transfer-Encoding: base64\r\n\r\n"];
	// base64 body wrapped at 76 chars
	NSString *b64 = B64([body dataUsingEncoding:NSUTF8StringEncoding]);
	NSMutableString *wrapped = [NSMutableString string];
	for (NSUInteger i = 0; i < b64.length; i += 76) {
		NSUInteger len = MIN((NSUInteger)76, b64.length - i);
		[wrapped appendString:[b64 substringWithRange:NSMakeRange(i, len)]];
		[wrapped appendString:@"\r\n"];
	}
	NSString *full = [h stringByAppendingString:wrapped];
	return [full dataUsingEncoding:NSUTF8StringEncoding];
}

@implementation GMSmtp

+ (BOOL)read:(GMConn *)c expect:(int)code {
	for (;;) {
		NSString *line = [c readLine];
		if (!line || line.length < 3) return NO;
		int got = [[line substringToIndex:3] intValue];
		BOOL more = line.length > 3 && [line characterAtIndex:3] == '-';
		if (!more) return got == code;
	}
}

+ (void)sendRaw:(NSData *)raw recipients:(NSArray *)recipients completion:(void (^)(BOOL, NSString *))done {
	dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
		GMAccount *a = [GMAccount shared];
		GMConn *c = [[GMConn alloc] init];
		NSString *err = nil;
		BOOL ok = NO;
		if (![c connectHost:a.smtpHost port:a.smtpPort tls:YES]) err = c.lastError ?: @"connect";
		else if (![self read:c expect:220]) err = @"greeting";
		else {
			[c writeString:@"EHLO gmail4s\r\n"]; [self read:c expect:250];
			[c writeString:@"AUTH LOGIN\r\n"];
			if (![self read:c expect:334]) err = @"auth";
			else {
				[c writeString:[B64Str(a.email) stringByAppendingString:@"\r\n"]]; [self read:c expect:334];
				[c writeString:[B64Str(a.password) stringByAppendingString:@"\r\n"]];
				if (![self read:c expect:235]) err = @"auth";
				else {
					[c writeString:[NSString stringWithFormat:@"MAIL FROM:<%@>\r\n", a.email]]; [self read:c expect:250];
					BOOL rcpt = recipients.count > 0;
					for (NSString *r in recipients) { [c writeString:[NSString stringWithFormat:@"RCPT TO:<%@>\r\n", r]]; if (![self read:c expect:250]) rcpt = NO; }
					if (!rcpt) err = @"recipient";
					else {
						[c writeString:@"DATA\r\n"];
						if (![self read:c expect:354]) err = @"data";
						else {
							// dot-stuff lines beginning with '.'
							NSString *msg = [[NSString alloc] initWithData:raw encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:raw encoding:NSISOLatin1StringEncoding];
							msg = [msg stringByReplacingOccurrencesOfString:@"\r\n." withString:@"\r\n.."];
							[c writeString:msg];
							[c writeString:@"\r\n.\r\n"];
							ok = [self read:c expect:250];
							if (!ok) err = @"rejected";
						}
					}
				}
			}
			[c writeString:@"QUIT\r\n"];
		}
		[c close];
		dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(ok, err); });
	});
}

@end
