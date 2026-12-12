#import "GMAccount.h"
#import <Security/Security.h>

static NSString *const kService = @"com.iphone4s67.gmail4s";

static NSString *FallbackPath(NSString *acc) {
	NSString *lib = [NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES) objectAtIndex:0];
	return [lib stringByAppendingPathComponent:[@".gm-" stringByAppendingString:acc]];
}
static NSMutableDictionary *Q(NSString *acc) {
	return [NSMutableDictionary dictionaryWithObjectsAndKeys:
		(__bridge id)kSecClassGenericPassword, (__bridge id)kSecClass,
		kService, (__bridge id)kSecAttrService, acc, (__bridge id)kSecAttrAccount, nil];
}
static NSString *KGet(NSString *acc) {
	NSMutableDictionary *q = Q(acc);
	[q setObject:(__bridge id)kCFBooleanTrue forKey:(__bridge id)kSecReturnData];
	[q setObject:(__bridge id)kSecMatchLimitOne forKey:(__bridge id)kSecMatchLimit];
	CFTypeRef res = NULL;
	if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &res) == errSecSuccess && res) {
		return [[NSString alloc] initWithData:(__bridge_transfer NSData *)res encoding:NSUTF8StringEncoding];
	}
	NSString *f = [NSString stringWithContentsOfFile:FallbackPath(acc) encoding:NSUTF8StringEncoding error:NULL];
	return f.length ? f : nil;
}
static void KSet(NSString *acc, NSString *val) {
	NSMutableDictionary *q = Q(acc);
	SecItemDelete((__bridge CFDictionaryRef)q);
	NSString *path = FallbackPath(acc);
	if (!val.length) { [[NSFileManager defaultManager] removeItemAtPath:path error:NULL]; return; }
	[q setObject:[val dataUsingEncoding:NSUTF8StringEncoding] forKey:(__bridge id)kSecValueData];
	[q setObject:(__bridge id)kSecAttrAccessibleAfterFirstUnlock forKey:(__bridge id)kSecAttrAccessible];
	SecItemAdd((__bridge CFDictionaryRef)q, NULL);
	[val writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

@implementation GMAccount

+ (instancetype)shared {
	static GMAccount *s; static dispatch_once_t o;
	dispatch_once(&o, ^{ s = [[GMAccount alloc] init]; });
	return s;
}

- (instancetype)init {
	if ((self = [super init])) {
		_email = KGet(@"email");
		_password = KGet(@"password");
	}
	return self;
}

- (BOOL)loggedIn { return _email.length && _password.length; }

- (NSString *)domain {
	NSRange at = [_email rangeOfString:@"@"];
	return at.location == NSNotFound ? @"gmail.com" : [[_email substringFromIndex:at.location + 1] lowercaseString];
}

- (NSString *)imapHost {
	NSString *d = [self domain];
	if ([d hasSuffix:@"yandex.ru"] || [d hasSuffix:@"yandex.com"] || [d hasSuffix:@"ya.ru"]) return @"imap.yandex.com";
	if ([d hasSuffix:@"mail.ru"] || [d hasSuffix:@"bk.ru"] || [d hasSuffix:@"inbox.ru"] || [d hasSuffix:@"list.ru"]) return @"imap.mail.ru";
	if ([d hasSuffix:@"outlook.com"] || [d hasSuffix:@"hotmail.com"] || [d hasSuffix:@"live.com"]) return @"outlook.office365.com";
	if ([d hasSuffix:@"icloud.com"] || [d hasSuffix:@"me.com"]) return @"imap.mail.me.com";
	return @"imap.gmail.com";
}
- (int)imapPort { return 993; }
- (NSString *)smtpHost {
	NSString *imap = [self imapHost];
	return [imap stringByReplacingOccurrencesOfString:@"imap" withString:@"smtp"];
}
- (int)smtpPort { return 465; }

- (NSString *)displayName {
	NSRange at = [_email rangeOfString:@"@"];
	return at.location == NSNotFound ? (_email ?: @"") : [_email substringToIndex:at.location];
}

- (void)setEmail:(NSString *)email password:(NSString *)password {
	_email = [[email stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
	_password = [password stringByReplacingOccurrencesOfString:@" " withString:@""];
	KSet(@"email", _email);
	KSet(@"password", _password);
}

- (void)signOut {
	_email = nil; _password = nil;
	KSet(@"email", nil);
	KSet(@"password", nil);
}

@end
