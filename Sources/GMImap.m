#import "GMImap.h"
#import "GMConn.h"
#import "GMAccount.h"
#import "GMMime.h"

static id EOLTOK, CLOSETOK;

@implementation GMImap {
	dispatch_queue_t _q;
	GMConn *_conn;
	BOOL _loggedIn;
	int _tagN;
	NSString *_selected;
	NSString *_lastErr;
	NSString *_lastStatusText;
	NSMutableDictionary *_folders;   // key -> IMAP path
	// tokenizer state
	NSString *_line;
	NSUInteger _pos;
}

+ (void)initialize { if (self == [GMImap class]) { EOLTOK = [NSObject new]; CLOSETOK = [NSObject new]; } }

+ (instancetype)shared {
	static GMImap *s; static dispatch_once_t o;
	dispatch_once(&o, ^{ s = [[GMImap alloc] init]; });
	return s;
}

- (instancetype)init {
	if ((self = [super init])) {
		_q = dispatch_queue_create("gm.imap", DISPATCH_QUEUE_SERIAL);
		_folders = [NSMutableDictionary dictionary];
	}
	return self;
}

#pragma mark Tokenizer

- (BOOL)nextRawLine { _line = [_conn readLine]; _pos = 0; return _line != nil; }

- (void)skipSpaces { while (_line && _pos < _line.length && [_line characterAtIndex:_pos] == ' ') _pos++; }

- (id)readToken {
	[self skipSpaces];
	if (!_line) return nil;
	if (_pos >= _line.length) return EOLTOK;
	unichar c = [_line characterAtIndex:_pos];
	if (c == '(') { _pos++; return [self readParen]; }
	if (c == ')') { _pos++; return CLOSETOK; }
	if (c == '"') return [self readQuoted];
	if (c == '{') return [self readLiteral];
	NSUInteger s = _pos;
	while (_pos < _line.length) {
		unichar d = [_line characterAtIndex:_pos];
		if (d == ' ' || d == '(' || d == ')') break;
		_pos++;
	}
	NSString *atom = [_line substringWithRange:NSMakeRange(s, _pos - s)];
	if ([atom caseInsensitiveCompare:@"NIL"] == NSOrderedSame) return [NSNull null];
	return atom;
}

- (NSArray *)readParen {
	NSMutableArray *arr = [NSMutableArray array];
	for (;;) {
		id t = [self readToken];
		if (t == CLOSETOK || t == nil) return arr;
		if (t == EOLTOK) { if (![self nextRawLine]) return arr; continue; }
		[arr addObject:t];
	}
}

- (NSString *)readQuoted {
	_pos++;
	NSMutableString *s = [NSMutableString string];
	while (_pos < _line.length) {
		unichar c = [_line characterAtIndex:_pos++];
		if (c == '\\' && _pos < _line.length) { [s appendFormat:@"%C", [_line characterAtIndex:_pos++]]; continue; }
		if (c == '"') break;
		[s appendFormat:@"%C", c];
	}
	return s;
}

- (NSString *)readLiteral {
	NSRange close = [_line rangeOfString:@"}" options:0 range:NSMakeRange(_pos, _line.length - _pos)];
	if (close.location == NSNotFound) { _pos = _line.length; return @""; }
	NSString *numStr = [_line substringWithRange:NSMakeRange(_pos + 1, close.location - _pos - 1)];
	NSUInteger n = (NSUInteger)[numStr integerValue];
	NSData *d = [_conn readBytes:n];
	NSString *s = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:d encoding:NSISOLatin1StringEncoding] ?: @"";
	[self nextRawLine];
	return s;
}

- (NSArray *)readResponse {
	if (![self nextRawLine]) return nil;
	NSMutableArray *out = [NSMutableArray array];
	for (;;) {
		id t = [self readToken];
		if (t == EOLTOK || t == nil) break;
		if (t == CLOSETOK) continue;
		[out addObject:t];
	}
	return out;
}

#pragma mark Commands

static NSString *Quote(NSString *s) {
	NSString *e = [[s stringByReplacingOccurrencesOfString:@"\\" withString:@"\\\\"] stringByReplacingOccurrencesOfString:@"\"" withString:@"\\\""];
	return [NSString stringWithFormat:@"\"%@\"", e];
}

- (BOOL)send:(NSString *)cmd collect:(NSMutableArray *)untagged {
	NSString *tag = [NSString stringWithFormat:@"A%03d", ++_tagN];
	if (![_conn writeString:[NSString stringWithFormat:@"%@ %@\r\n", tag, cmd]]) { _lastErr = _conn.lastError ?: @"write"; return NO; }
	for (;;) {
		NSArray *resp = [self readResponse];
		if (!resp) { _lastErr = _conn.lastError ?: @"read"; return NO; }
		if (resp.count == 0) continue;
		id first = [resp objectAtIndex:0];
		if ([first isKindOfClass:[NSString class]] && [first isEqualToString:tag]) {
			NSString *st = resp.count > 1 ? [resp objectAtIndex:1] : @"";
			_lastStatusText = resp.count > 2 ? [[resp subarrayWithRange:NSMakeRange(2, resp.count - 2)] componentsJoinedByString:@" "] : @"";
			return [st isKindOfClass:[NSString class]] && [st caseInsensitiveCompare:@"OK"] == NSOrderedSame;
		}
		if (untagged && [first isKindOfClass:[NSString class]] && [first isEqualToString:@"*"]) [untagged addObject:resp];
	}
}

- (void)drop { [_conn close]; _conn = nil; _loggedIn = NO; _selected = nil; }

- (BOOL)ensure {
	if (_conn && _loggedIn) return YES;
	[self drop];
	GMAccount *a = [GMAccount shared];
	if (!a.loggedIn) { _lastErr = @"no account"; return NO; }
	_conn = [[GMConn alloc] init];
	if (![_conn connectHost:a.imapHost port:a.imapPort tls:YES]) { _lastErr = _conn.lastError ?: @"connect"; [self drop]; return NO; }
	[self readResponse]; // greeting
	if (![self send:[NSString stringWithFormat:@"LOGIN %@ %@", Quote(a.email), Quote(a.password)] collect:nil]) {
		if (!_lastErr.length || [_lastErr rangeOfString:@"read"].location != NSNotFound) _lastErr = @"auth";
		[self drop];
		return NO;
	}
	_loggedIn = YES;
	[self loadFoldersLocked];
	return YES;
}

- (BOOL)imapSelect:(NSString *)path {
	if (path.length == 0) return NO;
	if ([_selected isEqualToString:path]) return YES;
	NSMutableArray *u = [NSMutableArray array];
	BOOL ok = [self send:[NSString stringWithFormat:@"SELECT %@", Quote(path)] collect:u];
	_selected = ok ? path : nil;
	return ok;
}

// Build the standard folder map from LIST (special-use flags, else by name).
- (void)loadFoldersLocked {
	[_folders removeAllObjects];
	[_folders setObject:@"INBOX" forKey:@"inbox"];
	NSMutableArray *u = [NSMutableArray array];
	if (![self send:@"LIST \"\" \"*\"" collect:u]) return;
	for (NSArray *r in u) {
		// * LIST (flags) sep name
		if (r.count < 5 || ![[r objectAtIndex:1] isEqualToString:@"LIST"]) continue;
		NSArray *flags = [[r objectAtIndex:2] isKindOfClass:[NSArray class]] ? [r objectAtIndex:2] : @[];
		NSString *name = [[r lastObject] isKindOfClass:[NSString class]] ? [r lastObject] : nil;
		if (!name) continue;
		NSString *fl = [[flags componentsJoinedByString:@" "] lowercaseString];
		NSString *ln = [name lowercaseString];
		void (^map)(NSString *, NSString *) = ^(NSString *flag, NSString *key) {
			if ([fl rangeOfString:flag].location != NSNotFound && ![_folders objectForKey:key]) [_folders setObject:name forKey:key];
		};
		map(@"\\sent", @"sent"); map(@"\\drafts", @"drafts"); map(@"\\trash", @"trash");
		map(@"\\junk", @"spam"); map(@"\\all", @"allmail"); map(@"\\important", @"important"); map(@"\\flagged", @"starred");
		// name fallbacks for servers without special-use
		if (![_folders objectForKey:@"sent"] && ([ln hasSuffix:@"sent mail"] || [ln isEqualToString:@"sent"])) [_folders setObject:name forKey:@"sent"];
		if (![_folders objectForKey:@"trash"] && ([ln hasSuffix:@"trash"] || [ln isEqualToString:@"deleted"])) [_folders setObject:name forKey:@"trash"];
		if (![_folders objectForKey:@"drafts"] && [ln hasSuffix:@"drafts"]) [_folders setObject:name forKey:@"drafts"];
		if (![_folders objectForKey:@"allmail"] && [ln hasSuffix:@"all mail"]) [_folders setObject:name forKey:@"allmail"];
	}
}

// (selectTarget, searchCommand) for a logical box.
- (void)resolveBox:(GMMailbox *)box target:(NSString **)target search:(NSString **)search {
	NSString *key = box.key ?: @"inbox";
	NSString *all = [_folders objectForKey:@"allmail"] ?: @"[Gmail]/All Mail";
	if (box.searchQuery.length) { *target = all; *search = [NSString stringWithFormat:@"UID SEARCH X-GM-RAW %@", Quote(box.searchQuery)]; return; }
	NSDictionary *cat = @{@"primary": @"category:primary", @"social": @"category:social", @"promotions": @"category:promotions",
		@"updates": @"category:updates", @"forums": @"category:forums"};
	if ([cat objectForKey:key]) { *target = @"INBOX"; *search = [NSString stringWithFormat:@"UID SEARCH X-GM-RAW %@", Quote([cat objectForKey:key])]; return; }
	if ([key isEqualToString:@"starred"]) { *target = all; *search = [NSString stringWithFormat:@"UID SEARCH X-GM-RAW %@", Quote(@"is:starred")]; return; }
	if ([key isEqualToString:@"important"]) { *target = all; *search = [NSString stringWithFormat:@"UID SEARCH X-GM-RAW %@", Quote(@"is:important")]; return; }
	if ([key isEqualToString:@"snoozed"]) { *target = all; *search = [NSString stringWithFormat:@"UID SEARCH X-GM-RAW %@", Quote(@"is:snoozed")]; return; }
	NSString *path = [_folders objectForKey:key] ?: box.path ?: @"INBOX";
	*target = path;
	*search = @"UID SEARCH ALL";
}

#pragma mark Parsing helpers

static NSString *FirstAddrName(id addrList, NSString **emailOut) {
	if (![addrList isKindOfClass:[NSArray class]] || [addrList count] == 0) return nil;
	NSArray *a = [addrList objectAtIndex:0];
	if (![a isKindOfClass:[NSArray class]] || a.count < 4) return nil;
	id name = [a objectAtIndex:0], mailbox = [a objectAtIndex:2], host = [a objectAtIndex:3];
	NSString *em = nil;
	if ([mailbox isKindOfClass:[NSString class]] && [host isKindOfClass:[NSString class]]) em = [NSString stringWithFormat:@"%@@%@", mailbox, host];
	if (emailOut) *emailOut = em;
	NSString *nm = [name isKindOfClass:[NSString class]] ? GMDecodeWord(name) : nil;
	return nm.length ? nm : em;
}

static NSDate *ParseInternalDate(NSString *s) {
	if (![s isKindOfClass:[NSString class]]) return nil;
	static NSDateFormatter *f; static dispatch_once_t o;
	dispatch_once(&o, ^{ f = [[NSDateFormatter alloc] init]; f.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"]; f.dateFormat = @"dd-MMM-yyyy HH:mm:ss Z"; });
	return [f dateFromString:s];
}

- (GMMessage *)messageFromFetch:(NSArray *)resp {
	NSArray *kv = nil;
	for (id t in resp) if ([t isKindOfClass:[NSArray class]]) { kv = t; break; }
	if (!kv) return nil;
	GMMessage *m = [[GMMessage alloc] init];
	for (NSUInteger i = 0; i + 1 < kv.count; i += 2) {
		id k = [kv objectAtIndex:i]; id v = [kv objectAtIndex:i + 1];
		if (![k isKindOfClass:[NSString class]]) continue;
		NSString *key = [(NSString *)k uppercaseString];
		if ([key isEqualToString:@"UID"]) m.uid = (uint32_t)[v integerValue];
		else if ([key isEqualToString:@"FLAGS"] && [v isKindOfClass:[NSArray class]]) {
			NSString *fl = [[v componentsJoinedByString:@" "] lowercaseString];
			m.unread = [fl rangeOfString:@"\\seen"].location == NSNotFound;
			m.starred = [fl rangeOfString:@"\\flagged"].location != NSNotFound;
		} else if ([key isEqualToString:@"INTERNALDATE"]) m.date = ParseInternalDate(v);
		else if ([key isEqualToString:@"ENVELOPE"] && [v isKindOfClass:[NSArray class]]) {
			NSArray *e = v;
			if (e.count > 1 && [[e objectAtIndex:1] isKindOfClass:[NSString class]]) m.subject = GMDecodeWord([e objectAtIndex:1]);
			if (e.count > 2) { NSString *em = nil; m.fromName = FirstAddrName([e objectAtIndex:2], &em); m.fromEmail = em; }
			if (e.count > 5) { NSString *em = nil; NSString *to = FirstAddrName([e objectAtIndex:5], &em); m.toLine = to; }
			if (e.count > 9 && [[e objectAtIndex:9] isKindOfClass:[NSString class]]) m.messageID = [e objectAtIndex:9];
		} else if ([key hasPrefix:@"BODY"] && [v isKindOfClass:[NSString class]]) {
			NSString *s = v;
			// the preview part may be base64/quoted-printable encoded — decode heuristically
			NSString *compact = [[s componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsJoinedByString:@""];
			NSCharacterSet *b64 = [NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/="];
			if (compact.length >= 16 && [[compact stringByTrimmingCharactersInSet:b64] length] == 0) {
				NSData *dec = GMDecodeBase64(compact);
				NSString *t = [[NSString alloc] initWithData:dec encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:dec encoding:NSISOLatin1StringEncoding];
				if (t.length) s = t;
			} else if ([s rangeOfString:@"=3D"].location != NSNotFound || [s rangeOfString:@"=\n"].location != NSNotFound) {
				NSData *dec = GMDecodeQuotedPrintable(s);
				NSString *t = [[NSString alloc] initWithData:dec encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:dec encoding:NSISOLatin1StringEncoding];
				if (t.length) s = t;
			}
			NSString *prev = [GMStripHTML(s) stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
			if (prev.length > 160) prev = [prev substringToIndex:160];
			m.snippet = prev;
		}
	}
	if (!m.subject.length) m.subject = @"";
	return m;
}

#pragma mark Public API

- (void)run:(BOOL (^)(void))work done:(void (^)(void))done {
	dispatch_async(_q, ^{
		work();
		dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(); });
	});
}

- (void)login:(void (^)(BOOL, NSString *))done {
	dispatch_async(_q, ^{
		[self drop];
		BOOL ok = [self ensure];
		NSString *err = ok ? nil : self->_lastErr;
		dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(ok, err); });
	});
}

- (void)mailboxes:(void (^)(NSArray *))done {
	dispatch_async(_q, ^{
		NSArray *boxes = @[];
		if ([self ensure]) boxes = [self buildBoxes];
		dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(boxes); });
	});
}

- (NSArray *)buildBoxes {
	// order as in the mock-up drawer
	NSArray *spec = @[@[@"primary", @"primary"], @[@"social", @"social"], @[@"promotions", @"promotions"], @[@"updates", @"updates"],
		@[@"starred", @"starred"], @[@"snoozed", @"snoozed"], @[@"important", @"important"],
		@[@"sent", @"sent"], @[@"drafts", @"drafts"], @[@"spam", @"spam"], @[@"trash", @"trash"], @[@"allmail", @"allmail"]];
	NSMutableArray *out = [NSMutableArray array];
	GMMailbox *inbox = [[GMMailbox alloc] init]; inbox.key = @"inbox"; inbox.path = @"INBOX";
	[out addObject:inbox];
	for (NSArray *s in spec) {
		GMMailbox *b = [[GMMailbox alloc] init];
		b.key = [s objectAtIndex:0];
		b.path = [_folders objectForKey:[s objectAtIndex:1]] ?: [_folders objectForKey:@"allmail"];
		[out addObject:b];
	}
	return out;
}

- (void)messagesInBox:(GMMailbox *)box offset:(NSInteger)offset limit:(NSInteger)limit completion:(void (^)(NSArray *, NSInteger, NSString *))done {
	dispatch_async(_q, ^{
		NSArray *msgs = @[]; NSInteger total = 0; NSString *err = nil;
		if (![self ensure]) err = self->_lastErr;
		else {
			NSString *target = nil, *search = nil;
			[self resolveBox:box target:&target search:&search];
			if (![self imapSelect:target]) err = self->_lastErr ?: @"select";
			else {
				NSMutableArray *u = [NSMutableArray array];
				if (![self send:search collect:u]) err = self->_lastErr ?: @"search";
				else {
					NSMutableArray *uids = [NSMutableArray array];
					for (NSArray *r in u) {
						if (r.count >= 2 && [[r objectAtIndex:1] isKindOfClass:[NSString class]] && [[r objectAtIndex:1] caseInsensitiveCompare:@"SEARCH"] == NSOrderedSame) {
							for (NSUInteger i = 2; i < r.count; i++) { NSInteger v = [[r objectAtIndex:i] integerValue]; if (v > 0) [uids addObject:@(v)]; }
						}
					}
					total = uids.count;
					NSInteger end = total - offset; if (end < 0) end = 0;
					NSInteger start = end - limit; if (start < 0) start = 0;
					if (end > start) {
						NSArray *window = [uids subarrayWithRange:NSMakeRange(start, end - start)];
						NSString *set = [window componentsJoinedByString:@","];
						NSMutableArray *fu = [NSMutableArray array];
						NSString *cmd = [NSString stringWithFormat:@"UID FETCH %@ (UID FLAGS INTERNALDATE ENVELOPE BODY.PEEK[1]<0.400>)", set];
						if ([self send:cmd collect:fu]) {
							NSMutableArray *list = [NSMutableArray array];
							for (NSArray *r in fu) {
								if (r.count >= 3 && [[r objectAtIndex:2] isKindOfClass:[NSString class]] && [[r objectAtIndex:2] caseInsensitiveCompare:@"FETCH"] == NSOrderedSame) {
									GMMessage *m = [self messageFromFetch:r];
									if (m) [list addObject:m];
								}
							}
							[list sortUsingComparator:^NSComparisonResult(GMMessage *a, GMMessage *b2) {
								if (a.date && b2.date) return [b2.date compare:a.date];
								return b2.uid > a.uid ? NSOrderedAscending : NSOrderedDescending;
							}];
							msgs = list;
						} else err = self->_lastErr;
					}
				}
			}
		}
		if (err) [self drop];
		dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(msgs, total, err); });
	});
}

// Walk a parsed BODYSTRUCTURE tree, recording each leaf part's IMAP number,
// type/subtype, transfer-encoding and charset.
- (void)collectParts:(NSArray *)node prefix:(NSString *)prefix into:(NSMutableArray *)out {
	if (![node isKindOfClass:[NSArray class]] || node.count == 0) return;
	id first = [node objectAtIndex:0];
	if ([first isKindOfClass:[NSArray class]]) {
		// multipart: leading elements are the child parts; next string is the subtype
		int idx = 1;
		for (id child in node) {
			if (![child isKindOfClass:[NSArray class]]) break;
			NSString *cp = prefix.length ? [NSString stringWithFormat:@"%@.%d", prefix, idx] : [NSString stringWithFormat:@"%d", idx];
			[self collectParts:child prefix:cp into:out];
			idx++;
		}
		return;
	}
	// single part: (type subtype (params...) id desc encoding size ...)
	NSString *type = [first isKindOfClass:[NSString class]] ? [(NSString *)first uppercaseString] : @"";
	NSString *subtype = (node.count > 1 && [[node objectAtIndex:1] isKindOfClass:[NSString class]]) ? [[node objectAtIndex:1] uppercaseString] : @"";
	NSString *enc = (node.count > 5 && [[node objectAtIndex:5] isKindOfClass:[NSString class]]) ? [[node objectAtIndex:5] uppercaseString] : @"";
	NSString *charset = @"utf-8";
	if (node.count > 2 && [[node objectAtIndex:2] isKindOfClass:[NSArray class]]) {
		NSArray *params = [node objectAtIndex:2];
		for (NSUInteger i = 0; i + 1 < params.count; i += 2)
			if ([[params objectAtIndex:i] isKindOfClass:[NSString class]] && [[params objectAtIndex:i] caseInsensitiveCompare:@"CHARSET"] == NSOrderedSame &&
			    [[params objectAtIndex:i + 1] isKindOfClass:[NSString class]]) charset = [params objectAtIndex:i + 1];
	}
	NSString *num = prefix.length ? prefix : @"1";
	[out addObject:@{@"num": num, @"type": type, @"subtype": subtype, @"enc": enc, @"charset": charset}];
}

// Fetch one body part and decode it to text using its transfer-encoding/charset.
- (NSString *)fetchPart:(NSString *)num uid:(uint32_t)uid enc:(NSString *)enc charset:(NSString *)charset {
	NSMutableArray *u = [NSMutableArray array];
	if (![self send:[NSString stringWithFormat:@"UID FETCH %u (BODY.PEEK[%@])", uid, num] collect:u]) return nil;
	NSString *raw = nil;
	for (NSArray *r in u) {
		if (r.count >= 3 && [[r objectAtIndex:2] isKindOfClass:[NSString class]] && [[r objectAtIndex:2] caseInsensitiveCompare:@"FETCH"] == NSOrderedSame) {
			NSArray *kv = nil; for (id t in r) if ([t isKindOfClass:[NSArray class]]) { kv = t; break; }
			for (NSUInteger i = 0; kv && i + 1 < kv.count; i += 2)
				if ([[kv objectAtIndex:i] isKindOfClass:[NSString class]] && [[kv objectAtIndex:i] hasPrefix:@"BODY"] &&
				    [[kv objectAtIndex:i + 1] isKindOfClass:[NSString class]]) raw = [kv objectAtIndex:i + 1];
		}
	}
	if (!raw) return nil;
	NSData *dec;
	if ([enc isEqualToString:@"BASE64"]) dec = GMDecodeBase64(raw);
	else if ([enc isEqualToString:@"QUOTED-PRINTABLE"]) dec = GMDecodeQuotedPrintable(raw);
	else dec = [raw dataUsingEncoding:NSISOLatin1StringEncoding] ?: [raw dataUsingEncoding:NSUTF8StringEncoding];
	NSString *text = [[NSString alloc] initWithData:dec encoding:GMEncodingForCharset(charset)];
	if (!text) text = [[NSString alloc] initWithData:dec encoding:NSUTF8StringEncoding];
	if (!text) text = [[NSString alloc] initWithData:dec encoding:NSISOLatin1StringEncoding];
	return text ?: @"";
}

- (void)openBody:(GMMessage *)m box:(GMMailbox *)box completion:(void (^)(BOOL))done {
	dispatch_async(_q, ^{
		BOOL ok = NO;
		if ([self ensure]) {
			NSString *target = nil, *search = nil; [self resolveBox:box target:&target search:&search];
			if ([self imapSelect:target]) {
				// 1) Ask the server for the MIME structure and fetch just the text parts.
				NSMutableArray *u = [NSMutableArray array];
				NSArray *bs = nil;
				if ([self send:[NSString stringWithFormat:@"UID FETCH %u (BODYSTRUCTURE)", m.uid] collect:u]) {
					for (NSArray *r in u) {
						if (r.count >= 3 && [[r objectAtIndex:2] isKindOfClass:[NSString class]] && [[r objectAtIndex:2] caseInsensitiveCompare:@"FETCH"] == NSOrderedSame) {
							NSArray *kv = nil; for (id t in r) if ([t isKindOfClass:[NSArray class]]) { kv = t; break; }
							for (NSUInteger i = 0; kv && i + 1 < kv.count; i += 2)
								if ([[kv objectAtIndex:i] isKindOfClass:[NSString class]] && [[kv objectAtIndex:i] caseInsensitiveCompare:@"BODYSTRUCTURE"] == NSOrderedSame &&
								    [[kv objectAtIndex:i + 1] isKindOfClass:[NSArray class]]) bs = [kv objectAtIndex:i + 1];
						}
					}
				}
				if (bs) {
					NSMutableArray *parts = [NSMutableArray array];
					[self collectParts:bs prefix:@"" into:parts];
					NSDictionary *htmlP = nil, *plainP = nil;
					for (NSDictionary *p in parts) {
						if (![[p objectForKey:@"type"] isEqualToString:@"TEXT"]) continue;
						if (!htmlP && [[p objectForKey:@"subtype"] isEqualToString:@"HTML"]) htmlP = p;
						if (!plainP && [[p objectForKey:@"subtype"] isEqualToString:@"PLAIN"]) plainP = p;
					}
					if (htmlP) {
						NSString *h = [self fetchPart:[htmlP objectForKey:@"num"] uid:m.uid enc:[htmlP objectForKey:@"enc"] charset:[htmlP objectForKey:@"charset"]];
						if (h.length) { m.bodyHTML = h; m.body = GMStripHTML(h); ok = YES; }
					}
					if (plainP) {
						NSString *p = [self fetchPart:[plainP objectForKey:@"num"] uid:m.uid enc:[plainP objectForKey:@"enc"] charset:[plainP objectForKey:@"charset"]];
						if (p.length) { if (!m.body.length) m.body = p; ok = YES; }
					}
				}
				// 2) Fallback: whole message + local MIME walk.
				if (!ok) {
					NSMutableArray *u2 = [NSMutableArray array];
					if ([self send:[NSString stringWithFormat:@"UID FETCH %u (BODY.PEEK[])", m.uid] collect:u2]) {
						for (NSArray *r in u2) {
							if (r.count >= 3 && [[r objectAtIndex:2] isKindOfClass:[NSString class]] && [[r objectAtIndex:2] caseInsensitiveCompare:@"FETCH"] == NSOrderedSame) {
								NSArray *kv = nil; for (id t in r) if ([t isKindOfClass:[NSArray class]]) { kv = t; break; }
								for (NSUInteger i = 0; kv && i + 1 < kv.count; i += 2) {
									if ([[kv objectAtIndex:i] isKindOfClass:[NSString class]] && [[kv objectAtIndex:i] hasPrefix:@"BODY"] && [[kv objectAtIndex:i + 1] isKindOfClass:[NSString class]]) {
										NSString *raw = [kv objectAtIndex:i + 1];
										NSData *data = [raw dataUsingEncoding:NSUTF8StringEncoding] ?: [raw dataUsingEncoding:NSISOLatin1StringEncoding];
										NSString *html = nil;
										m.body = GMBestText(data, &html);
										m.bodyHTML = html;
										ok = m.body.length > 0 || html.length > 0;
									}
								}
							}
						}
					}
				}
				if (ok && m.unread) { [self send:[NSString stringWithFormat:@"UID STORE %u +FLAGS (\\Seen)", m.uid] collect:nil]; m.unread = NO; }
			}
		}
		if (!ok) [self drop];
		dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(ok); });
	});
}

- (void)flag:(NSString *)flag on:(BOOL)on message:(GMMessage *)m box:(GMMailbox *)box done:(void (^)(BOOL))done {
	dispatch_async(_q, ^{
		BOOL ok = NO;
		if ([self ensure]) {
			NSString *target = nil, *search = nil; [self resolveBox:box target:&target search:&search];
			if ([self imapSelect:target]) ok = [self send:[NSString stringWithFormat:@"UID STORE %u %@FLAGS (%@)", m.uid, on ? @"+" : @"-", flag] collect:nil];
		}
		if (!ok) [self drop];
		dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(ok); });
	});
}

- (void)setStarred:(BOOL)star message:(GMMessage *)m box:(GMMailbox *)box done:(void (^)(BOOL))done {
	[self flag:@"\\Flagged" on:star message:m box:box done:done];
}
- (void)setSeen:(BOOL)seen message:(GMMessage *)m box:(GMMailbox *)box done:(void (^)(BOOL))done {
	[self flag:@"\\Seen" on:seen message:m box:box done:done];
}

- (void)deleteMessage:(GMMessage *)m box:(GMMailbox *)box done:(void (^)(BOOL))done {
	dispatch_async(_q, ^{
		BOOL ok = NO;
		if ([self ensure]) {
			NSString *target = nil, *search = nil; [self resolveBox:box target:&target search:&search];
			NSString *trash = [self->_folders objectForKey:@"trash"] ?: @"[Gmail]/Trash";
			if ([self imapSelect:target]) {
				if ([target isEqualToString:trash]) {
					ok = [self send:[NSString stringWithFormat:@"UID STORE %u +FLAGS (\\Deleted)", m.uid] collect:nil];
					if (ok) [self send:@"EXPUNGE" collect:nil];
				} else {
					[self send:[NSString stringWithFormat:@"UID COPY %u %@", m.uid, Quote(trash)] collect:nil];
					ok = [self send:[NSString stringWithFormat:@"UID STORE %u +FLAGS (\\Deleted)", m.uid] collect:nil];
					if (ok) [self send:@"EXPUNGE" collect:nil];
				}
			}
		}
		if (!ok) [self drop];
		dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(ok); });
	});
}

- (void)appendSent:(NSData *)raw done:(void (^)(BOOL))done {
	dispatch_async(_q, ^{
		BOOL ok = NO;
		if ([self ensure]) {
			NSString *sent = [self->_folders objectForKey:@"sent"] ?: @"[Gmail]/Sent Mail";
			NSString *tag = [NSString stringWithFormat:@"A%03d", ++self->_tagN];
			NSString *cmd = [NSString stringWithFormat:@"%@ APPEND %@ (\\Seen) {%lu}\r\n", tag, Quote(sent), (unsigned long)raw.length];
			if ([self->_conn writeString:cmd]) {
				NSString *cont = [self readLineLocked]; // expect "+ ..."
				if ([cont hasPrefix:@"+"]) {
					NSString *b64 = [[NSString alloc] initWithData:raw encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:raw encoding:NSISOLatin1StringEncoding];
					if ([self->_conn writeString:b64] && [self->_conn writeString:@"\r\n"]) {
						for (;;) {
							NSArray *resp = [self readResponse];
							if (!resp) break;
							if (resp.count && [[resp objectAtIndex:0] isEqualToString:tag]) { ok = resp.count > 1 && [[resp objectAtIndex:1] caseInsensitiveCompare:@"OK"] == NSOrderedSame; break; }
						}
					}
				}
			}
		}
		if (!ok) [self drop];
		dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(ok); });
	});
}

- (NSString *)readLineLocked { return [_conn readLine]; }

- (void)disconnect { dispatch_async(_q, ^{ if (self->_conn) [self->_conn writeString:@"A999 LOGOUT\r\n"]; [self drop]; }); }

@end
