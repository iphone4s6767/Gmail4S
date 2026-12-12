#import "GMMime.h"

NSStringEncoding GMEncodingForCharset(NSString *charset) {
	NSString *c = [[charset lowercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if (!c.length || [c hasPrefix:@"utf-8"] || [c hasPrefix:@"utf8"]) return NSUTF8StringEncoding;
	if ([c hasPrefix:@"windows-1251"] || [c hasPrefix:@"cp1251"]) return NSWindowsCP1251StringEncoding;
	if ([c hasPrefix:@"koi8-r"] || [c hasPrefix:@"koi8"]) return CFStringConvertEncodingToNSStringEncoding(kCFStringEncodingKOI8_R);
	if ([c hasPrefix:@"iso-8859-5"]) return CFStringConvertEncodingToNSStringEncoding(kCFStringEncodingISOLatin5);
	if ([c hasPrefix:@"iso-8859-1"] || [c hasPrefix:@"latin1"]) return NSISOLatin1StringEncoding;
	if ([c hasPrefix:@"windows-1252"] || [c hasPrefix:@"cp1252"]) return NSWindowsCP1252StringEncoding;
	if ([c hasPrefix:@"ascii"] || [c hasPrefix:@"us-ascii"]) return NSASCIIStringEncoding;
	if ([c hasPrefix:@"gb2312"] || [c hasPrefix:@"gbk"] || [c hasPrefix:@"gb18030"]) return CFStringConvertEncodingToNSStringEncoding(kCFStringEncodingGB_18030_2000);
	if ([c hasPrefix:@"big5"]) return CFStringConvertEncodingToNSStringEncoding(kCFStringEncodingBig5);
	if ([c hasPrefix:@"shift_jis"] || [c hasPrefix:@"shift-jis"] || [c hasPrefix:@"sjis"]) return NSShiftJISStringEncoding;
	if ([c hasPrefix:@"iso-2022-jp"]) return NSISO2022JPStringEncoding;
	return NSUTF8StringEncoding;
}

NSData *GMDecodeBase64(NSString *s) {
	s = [[s componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsJoinedByString:@""];
	if (s.length == 0) return [NSData data];
	if ([NSData instancesRespondToSelector:@selector(initWithBase64EncodedString:options:)]) {
		NSData *d = [[NSData alloc] initWithBase64EncodedString:s options:NSDataBase64DecodingIgnoreUnknownCharacters];
		if (d) return d;
	}
	// Manual decoder (iOS 6 has no NSData base64 before 7).
	static const char *tbl = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
	int rev[256]; for (int i = 0; i < 256; i++) rev[i] = -1;
	for (int i = 0; i < 64; i++) rev[(unsigned char)tbl[i]] = i;
	NSMutableData *out = [NSMutableData data];
	const char *p = [s UTF8String];
	int acc = 0, bits = 0;
	for (; p && *p; p++) {
		if (*p == '=') break;
		int v = rev[(unsigned char)*p];
		if (v < 0) continue;
		acc = (acc << 6) | v; bits += 6;
		if (bits >= 8) { bits -= 8; uint8_t b = (acc >> bits) & 0xFF; [out appendBytes:&b length:1]; }
	}
	return out;
}

static int GMHexVal(unichar c) {
	if (c >= '0' && c <= '9') return c - '0';
	if (c >= 'A' && c <= 'F') return c - 'A' + 10;
	if (c >= 'a' && c <= 'f') return c - 'a' + 10;
	return -1;
}

NSData *GMDecodeQuotedPrintable(NSString *s) {
	NSMutableData *out = [NSMutableData data];
	NSUInteger n = s.length, i = 0;
	while (i < n) {
		unichar c = [s characterAtIndex:i];
		if (c == '=' && i + 2 < n) {
			unichar a = [s characterAtIndex:i + 1], b = [s characterAtIndex:i + 2];
			if (a == '\r' || a == '\n') { i += (a == '\r' && b == '\n') ? 3 : 2; continue; } // soft break
			int hi = GMHexVal(a), lo = GMHexVal(b);
			if (hi >= 0 && lo >= 0) { uint8_t v = (uint8_t)((hi << 4) | lo); [out appendBytes:&v length:1]; i += 3; continue; }
		}
		char ch = (char)(c & 0xFF);
		[out appendBytes:&ch length:1];
		i++;
	}
	return out;
}

// One =?charset?enc?text?= token.
static NSString *DecodeOneWord(NSString *charset, NSString *enc, NSString *text) {
	NSStringEncoding e = GMEncodingForCharset(charset);
	NSData *d;
	if ([[enc uppercaseString] isEqualToString:@"B"]) {
		d = GMDecodeBase64(text);
	} else { // Q
		NSString *t = [text stringByReplacingOccurrencesOfString:@"_" withString:@" "];
		d = GMDecodeQuotedPrintable(t);
	}
	NSString *r = [[NSString alloc] initWithData:d encoding:e];
	if (!r) r = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
	return r ?: text;
}

NSString *GMDecodeWord(NSString *s) {
	if (!s.length || [s rangeOfString:@"=?"].location == NSNotFound) return s ?: @"";
	NSMutableString *out = [NSMutableString string];
	NSScanner *sc = [NSScanner scannerWithString:s];
	sc.charactersToBeSkipped = nil;
	while (![sc isAtEnd]) {
		NSString *plain = nil;
		if ([sc scanUpToString:@"=?" intoString:&plain]) {
			// collapse whitespace that separates two encoded words
			[out appendString:plain];
		}
		if ([sc isAtEnd]) break;
		NSUInteger save = sc.scanLocation;
		[sc scanString:@"=?" intoString:NULL];
		NSString *charset = nil, *enc = nil, *text = nil;
		BOOL ok = [sc scanUpToString:@"?" intoString:&charset] && [sc scanString:@"?" intoString:NULL]
			&& [sc scanUpToString:@"?" intoString:&enc] && [sc scanString:@"?" intoString:NULL]
			&& [sc scanUpToString:@"?=" intoString:&text] && [sc scanString:@"?=" intoString:NULL];
		if (ok && charset && enc) {
			[out appendString:DecodeOneWord(charset, enc, text ?: @"")];
		} else {
			sc.scanLocation = save;
			[out appendString:@"=?"];
			sc.scanLocation = save + 2;
		}
	}
	return out;
}

NSString *GMStripHTML(NSString *html) {
	if (!html.length) return @"";
	NSString *s = html;
	for (NSString *tag in @[@"script", @"style", @"head"]) {
		NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:[NSString stringWithFormat:@"<%@[^>]*>.*?</%@>", tag, tag]
			options:NSRegularExpressionCaseInsensitive | NSRegularExpressionDotMatchesLineSeparators error:NULL];
		s = [re stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@""];
	}
	s = [s stringByReplacingOccurrencesOfString:@"<br>" withString:@"\n" options:NSCaseInsensitiveSearch range:NSMakeRange(0, s.length)];
	s = [s stringByReplacingOccurrencesOfString:@"<br/>" withString:@"\n" options:NSCaseInsensitiveSearch range:NSMakeRange(0, s.length)];
	s = [s stringByReplacingOccurrencesOfString:@"<br />" withString:@"\n" options:NSCaseInsensitiveSearch range:NSMakeRange(0, s.length)];
	s = [s stringByReplacingOccurrencesOfString:@"</p>" withString:@"\n\n" options:NSCaseInsensitiveSearch range:NSMakeRange(0, s.length)];
	s = [s stringByReplacingOccurrencesOfString:@"</div>" withString:@"\n" options:NSCaseInsensitiveSearch range:NSMakeRange(0, s.length)];
	NSRegularExpression *tags = [NSRegularExpression regularExpressionWithPattern:@"<[^>]+>" options:0 error:NULL];
	s = [tags stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@""];
	NSDictionary *ent = @{@"&nbsp;": @" ", @"&amp;": @"&", @"&lt;": @"<", @"&gt;": @">", @"&quot;": @"\"", @"&#39;": @"'", @"&mdash;": @"—", @"&rsquo;": @"'", @"&ldquo;": @"\"", @"&rdquo;": @"\""};
	for (NSString *k in ent) s = [s stringByReplacingOccurrencesOfString:k withString:[ent objectForKey:k]];
	// numeric entities
	NSRegularExpression *num = [NSRegularExpression regularExpressionWithPattern:@"&#(\\d+);" options:0 error:NULL];
	NSMutableString *ms = [s mutableCopy];
	NSArray *matches = [num matchesInString:s options:0 range:NSMakeRange(0, s.length)];
	for (NSTextCheckingResult *m in [matches reverseObjectEnumerator]) {
		int code = [[s substringWithRange:[m rangeAtIndex:1]] intValue];
		if (code > 0) [ms replaceCharactersInRange:m.range withString:[NSString stringWithFormat:@"%C", (unichar)code]];
	}
	s = ms;
	// collapse excess blank lines
	NSRegularExpression *blanks = [NSRegularExpression regularExpressionWithPattern:@"\n[ \t]*\n([ \t]*\n)+" options:0 error:NULL];
	s = [blanks stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@"\n\n"];
	return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

// --- tiny MIME tree ---

static NSString *HeaderValue(NSString *headers, NSString *name) {
	NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:[NSString stringWithFormat:@"(?mi)^%@:[ \\t]*(.*(?:\\r?\\n[ \\t].*)*)", name] options:0 error:NULL];
	NSTextCheckingResult *m = [re firstMatchInString:headers options:0 range:NSMakeRange(0, headers.length)];
	if (!m) return nil;
	NSString *v = [headers substringWithRange:[m rangeAtIndex:1]];
	v = [v stringByReplacingOccurrencesOfString:@"\r\n" withString:@" "];
	v = [v stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
	return [v stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSString *Param(NSString *headerValue, NSString *key) {
	if (!headerValue) return nil;
	NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:[NSString stringWithFormat:@"(?i)%@[ \\t]*=[ \\t]*\"?([^\";]+)\"?", key] options:0 error:NULL];
	NSTextCheckingResult *m = [re firstMatchInString:headerValue options:0 range:NSMakeRange(0, headerValue.length)];
	return m ? [[headerValue substringWithRange:[m rangeAtIndex:1]] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : nil;
}

// Splits raw bytes into (headers string, body data) at the first blank line.
static void SplitMessage(NSData *raw, NSString **headersOut, NSData **bodyOut) {
	const char *b = raw.bytes; NSUInteger n = raw.length;
	NSUInteger split = n; NSUInteger skip = 0;
	for (NSUInteger i = 0; i + 1 < n; i++) {
		if (b[i] == '\n' && b[i + 1] == '\n') { split = i; skip = 2; break; }
		if (i + 3 < n && b[i] == '\r' && b[i + 1] == '\n' && b[i + 2] == '\r' && b[i + 3] == '\n') { split = i; skip = 4; break; }
	}
	NSData *hd = [raw subdataWithRange:NSMakeRange(0, split)];
	*headersOut = [[NSString alloc] initWithData:hd encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:hd encoding:NSISOLatin1StringEncoding] ?: @"";
	NSUInteger bodyStart = MIN(n, split + skip);
	*bodyOut = [raw subdataWithRange:NSMakeRange(bodyStart, n - bodyStart)];
}

static NSString *DecodePart(NSString *headers, NSData *body) {
	NSString *cte = [[HeaderValue(headers, @"Content-Transfer-Encoding") lowercaseString] ?: @"" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	NSString *ct = HeaderValue(headers, @"Content-Type");
	NSString *charset = Param(ct, @"charset") ?: @"utf-8";
	NSData *decoded = body;
	if ([cte isEqualToString:@"base64"]) {
		decoded = GMDecodeBase64([[NSString alloc] initWithData:body encoding:NSASCIIStringEncoding] ?: @"");
	} else if ([cte isEqualToString:@"quoted-printable"]) {
		NSString *s = [[NSString alloc] initWithData:body encoding:NSISOLatin1StringEncoding] ?: @"";
		decoded = GMDecodeQuotedPrintable(s);
	}
	NSString *text = [[NSString alloc] initWithData:decoded encoding:GMEncodingForCharset(charset)];
	if (!text) text = [[NSString alloc] initWithData:decoded encoding:NSUTF8StringEncoding];
	if (!text) text = [[NSString alloc] initWithData:decoded encoding:NSISOLatin1StringEncoding];
	return text ?: @"";
}

// Recursively walk the MIME tree collecting the best text/plain and text/html.
static void Walk(NSData *raw, NSMutableString *plain, NSMutableString *html, int depth) {
	if (depth > 8) return;
	NSString *headers; NSData *body;
	SplitMessage(raw, &headers, &body);
	NSString *ct = [HeaderValue(headers, @"Content-Type") ?: @"text/plain" lowercaseString];
	if ([ct rangeOfString:@"multipart/"].location != NSNotFound) {
		NSString *boundary = Param(HeaderValue(headers, @"Content-Type"), @"boundary");
		if (!boundary.length) return;
		NSData *sep = [[@"--" stringByAppendingString:boundary] dataUsingEncoding:NSASCIIStringEncoding];
		NSMutableArray *ranges = [NSMutableArray array];
		NSRange search = NSMakeRange(0, body.length);
		while (1) {
			NSRange r = [body rangeOfData:sep options:0 range:search];
			if (r.location == NSNotFound) break;
			[ranges addObject:[NSValue valueWithRange:r]];
			search = NSMakeRange(NSMaxRange(r), body.length - NSMaxRange(r));
		}
		BOOL preferHtml = [ct rangeOfString:@"alternative"].location != NSNotFound;
		for (NSUInteger i = 0; i + 1 < ranges.count; i++) {
			NSRange a = [[ranges objectAtIndex:i] rangeValue];
			NSRange b = [[ranges objectAtIndex:i + 1] rangeValue];
			NSUInteger start = NSMaxRange(a);
			// skip CRLF after boundary
			const char *bb = body.bytes;
			while (start < b.location && (bb[start] == '\r' || bb[start] == '\n')) start++;
			if (start >= b.location) continue;
			NSData *sub = [body subdataWithRange:NSMakeRange(start, b.location - start)];
			Walk(sub, plain, html, depth + 1);
		}
		(void)preferHtml;
		return;
	}
	NSString *decoded = DecodePart(headers, body);
	NSString *disp = [HeaderValue(headers, @"Content-Disposition") lowercaseString];
	if ([disp rangeOfString:@"attachment"].location != NSNotFound) return;
	if ([ct rangeOfString:@"text/html"].location != NSNotFound) {
		if (html.length == 0) [html appendString:decoded];
	} else if ([ct rangeOfString:@"text/"].location != NSNotFound || ct.length == 0) {
		if (plain.length == 0) [plain appendString:decoded];
	}
}

// Last-resort extractor: strip HTML from the whole message and drop MIME noise
// (headers, boundaries, long base64 blobs). Guarantees we show something.
static NSString *BruteText(NSData *raw) {
	// Operate on the body only; the leading RFC822 headers are never content.
	NSString *headers = nil; NSData *body = nil;
	SplitMessage(raw, &headers, &body);
	NSString *s = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:body encoding:NSISOLatin1StringEncoding] ?: @"";
	NSString *stripped = GMStripHTML(s);
	NSArray *lines = [stripped componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
	NSMutableArray *keep = [NSMutableArray array];
	NSCharacterSet *b64set = [NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/="];
	NSRegularExpression *hdr = [NSRegularExpression regularExpressionWithPattern:@"^[A-Za-z][A-Za-z0-9-]{1,40}:\\s" options:0 error:NULL];
	for (NSString *raw2 in lines) {
		NSString *ln = [raw2 stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
		if (ln.length == 0) { if (keep.count && ![[keep lastObject] isEqualToString:@""]) [keep addObject:@""]; continue; }
		if ([ln hasPrefix:@"--"] && ln.length > 10) continue;                       // boundary
		if ([ln rangeOfString:@"Content-" options:NSCaseInsensitiveSearch].location == 0) continue;
		// MIME/RFC822 header-ish lines (Delivered-To:, Received:, ARC-Seal:, DKIM-Signature:, etc.)
		if ([hdr firstMatchInString:ln options:0 range:NSMakeRange(0, ln.length)]) continue;
		if ([ln rangeOfString:@"=?"].location != NSNotFound && [ln rangeOfString:@"?="].location != NSNotFound) { [keep addObject:GMDecodeWord(ln)]; continue; }
		// long, space-free, base64-only line => encoded blob, skip
		if (ln.length > 60 && [ln rangeOfString:@" "].location == NSNotFound &&
		    [[ln stringByTrimmingCharactersInSet:b64set] length] == 0) continue;
		[keep addObject:ln];
	}
	NSString *out = [[keep componentsJoinedByString:@"\n"] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	return out;
}

NSString *GMBestText(NSData *raw, NSString **htmlOut) {
	NSMutableString *plain = [NSMutableString string], *html = [NSMutableString string];
	Walk(raw, plain, html, 0);
	if (htmlOut) *htmlOut = html.length ? html : nil;
	if (plain.length) {
		NSString *p = [plain stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
		if (p.length) return p;
	}
	if (html.length) {
		NSString *h = GMStripHTML(html);
		if (h.length) return h;
	}
	return BruteText(raw);
}
