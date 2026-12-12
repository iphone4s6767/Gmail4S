#import "GMConn.h"

static const NSTimeInterval kTimeout = 30.0;

@implementation GMConn {
	NSInputStream *_in;
	NSOutputStream *_out;
	NSMutableData *_buf;        // bytes read but not yet consumed
}

- (instancetype)init {
	if ((self = [super init])) _buf = [NSMutableData data];
	return self;
}

- (void)dealloc { [self close]; }

- (BOOL)connectHost:(NSString *)host port:(int)port tls:(BOOL)tls {
	CFReadStreamRef rs = NULL; CFWriteStreamRef ws = NULL;
	CFStreamCreatePairWithSocketToHost(NULL, (__bridge CFStringRef)host, (UInt32)port, &rs, &ws);
	if (!rs || !ws) { _lastError = @"socket"; return NO; }
	_in = (__bridge_transfer NSInputStream *)rs;
	_out = (__bridge_transfer NSOutputStream *)ws;
	[_in open];
	[_out open];
	if (![self waitOpen]) return NO;
	if (tls && ![self startTLS]) return NO;
	return YES;
}

- (BOOL)startTLS {
	// Negotiated TLS, standard chain validation (needs a trusted root on device).
	if (![_in setProperty:NSStreamSocketSecurityLevelNegotiatedSSL forKey:NSStreamSocketSecurityLevelKey] ||
	    ![_out setProperty:NSStreamSocketSecurityLevelNegotiatedSSL forKey:NSStreamSocketSecurityLevelKey]) {
		_lastError = @"tls-set";
		return NO;
	}
	// Give the handshake a moment; errors surface on first read/write.
	NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:kTimeout];
	while ([_in streamStatus] < NSStreamStatusOpen || [_out streamStatus] < NSStreamStatusOpen) {
		if ([self failed] || [[NSDate date] compare:deadline] == NSOrderedDescending) return [self fail:@"tls"];
		[[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
	}
	return YES;
}

- (BOOL)waitOpen {
	NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:kTimeout];
	while (([_in streamStatus] != NSStreamStatusOpen || [_out streamStatus] != NSStreamStatusOpen)) {
		if ([self failed]) return [self fail:@"connect"];
		if ([[NSDate date] compare:deadline] == NSOrderedDescending) return [self fail:@"timeout"];
		[[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
	}
	return YES;
}

- (BOOL)failed {
	return [_in streamStatus] == NSStreamStatusError || [_out streamStatus] == NSStreamStatusError ||
	       [_in streamStatus] == NSStreamStatusClosed;
}

- (BOOL)fail:(NSString *)why {
	NSError *e = [_in streamError] ?: [_out streamError];
	_lastError = e ? [NSString stringWithFormat:@"%@: %@", why, e.localizedDescription] : why;
	return NO;
}

- (BOOL)writeString:(NSString *)s {
	NSData *d = [s dataUsingEncoding:NSUTF8StringEncoding];
	const uint8_t *p = d.bytes; NSUInteger left = d.length;
	NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:kTimeout];
	while (left > 0) {
		if ([self failed]) return [self fail:@"write"];
		if ([[NSDate date] compare:deadline] == NSOrderedDescending) return [self fail:@"write-timeout"];
		if (![_out hasSpaceAvailable]) {
			[[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
			continue;
		}
		NSInteger n = [_out write:p maxLength:left];
		if (n < 0) return [self fail:@"write"];
		p += n; left -= n;
	}
	return YES;
}

// Pull more bytes into _buf (returns NO on error/timeout). eofOK: closing is fine.
- (BOOL)pump:(NSDate *)deadline {
	uint8_t tmp[4096];
	while (![_in hasBytesAvailable]) {
		if ([_in streamStatus] == NSStreamStatusError) return [self fail:@"read"];
		if ([_in streamStatus] == NSStreamStatusAtEnd) return NO;
		if ([[NSDate date] compare:deadline] == NSOrderedDescending) return [self fail:@"read-timeout"];
		[[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
	}
	NSInteger n = [_in read:tmp maxLength:sizeof(tmp)];
	if (n < 0) return [self fail:@"read"];
	if (n == 0) return NO;
	[_buf appendBytes:tmp length:n];
	return YES;
}

- (NSString *)readLine {
	NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:kTimeout];
	for (;;) {
		const char *bytes = _buf.bytes;
		for (NSUInteger i = 0; i < _buf.length; i++) {
			if (bytes[i] == '\n') {
				NSUInteger end = i;
				if (end > 0 && bytes[end - 1] == '\r') end--;
				NSData *lineData = [_buf subdataWithRange:NSMakeRange(0, end)];
				[_buf replaceBytesInRange:NSMakeRange(0, i + 1) withBytes:NULL length:0];
				NSString *s = [[NSString alloc] initWithData:lineData encoding:NSUTF8StringEncoding];
				if (!s) s = [[NSString alloc] initWithData:lineData encoding:NSISOLatin1StringEncoding];
				return s ?: @"";
			}
		}
		if (![self pump:deadline]) return nil;
	}
}

- (NSData *)readBytes:(NSUInteger)n {
	NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:kTimeout];
	while (_buf.length < n) {
		if (![self pump:deadline]) return nil;
	}
	NSData *out = [_buf subdataWithRange:NSMakeRange(0, n)];
	[_buf replaceBytesInRange:NSMakeRange(0, n) withBytes:NULL length:0];
	return out;
}

- (void)close {
	[_in close]; [_out close];
	_in = nil; _out = nil;
}

@end
