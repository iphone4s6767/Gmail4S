#import "GMMessage.h"

@implementation GMMessage

- (void)encodeWithCoder:(NSCoder *)c {
	[c encodeInt32:(int32_t)self.uid forKey:@"uid"];
	[c encodeObject:self.fromName forKey:@"fn"];
	[c encodeObject:self.fromEmail forKey:@"fe"];
	[c encodeObject:self.toLine forKey:@"to"];
	[c encodeObject:self.subject forKey:@"sub"];
	[c encodeObject:self.snippet forKey:@"snip"];
	[c encodeObject:self.date forKey:@"date"];
	[c encodeBool:self.unread forKey:@"unread"];
	[c encodeBool:self.starred forKey:@"star"];
	[c encodeObject:self.messageID forKey:@"mid"];
	// body is intentionally not cached (fetched on open)
}

- (instancetype)initWithCoder:(NSCoder *)c {
	if ((self = [super init])) {
		_uid = (uint32_t)[c decodeInt32ForKey:@"uid"];
		_fromName = [c decodeObjectForKey:@"fn"];
		_fromEmail = [c decodeObjectForKey:@"fe"];
		_toLine = [c decodeObjectForKey:@"to"];
		_subject = [c decodeObjectForKey:@"sub"];
		_snippet = [c decodeObjectForKey:@"snip"];
		_date = [c decodeObjectForKey:@"date"];
		_unread = [c decodeBoolForKey:@"unread"];
		_starred = [c decodeBoolForKey:@"star"];
		_messageID = [c decodeObjectForKey:@"mid"];
	}
	return self;
}

@end

@implementation GMMailbox
@end
