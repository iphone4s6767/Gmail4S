#import "GMDrawer.h"
#import "GMStyle.h"
#import "GMStrings.h"
#import "GMAccount.h"
#import <objc/runtime.h>

// Minimal line icons (Core Graphics) for the drawer rows.
static UIImage *LineIcon(NSString *name, CGFloat s, UIColor *color) {
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	[color setStroke]; [color setFill];
	CGFloat lw = s * 0.08; CGContextSetLineWidth(ctx, lw);
	CGContextSetLineCap(ctx, kCGLineCapRound); CGContextSetLineJoin(ctx, kCGLineJoinRound);
	CGFloat m = s * 0.16, r = s - 2 * m;
	UIBezierPath *p = [UIBezierPath bezierPath];
	if ([name isEqualToString:@"inbox"]) {
		[p appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(m, m, r, r) cornerRadius:s * 0.08]];
		[p moveToPoint:CGPointMake(m, s * 0.6)]; [p addLineToPoint:CGPointMake(s * 0.34, s * 0.6)];
		[p addLineToPoint:CGPointMake(s * 0.42, s * 0.72)]; [p addLineToPoint:CGPointMake(s * 0.58, s * 0.72)];
		[p addLineToPoint:CGPointMake(s * 0.66, s * 0.6)]; [p addLineToPoint:CGPointMake(s - m, s * 0.6)];
		[p stroke];
	} else if ([name isEqualToString:@"people"]) {
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.3, s * 0.2, s * 0.24, s * 0.24)] stroke];
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.56, s * 0.28, s * 0.18, s * 0.18)] stroke];
		UIBezierPath *b = [UIBezierPath bezierPath]; [b moveToPoint:CGPointMake(s * 0.24, s * 0.74)]; [b addQuadCurveToPoint:CGPointMake(s * 0.6, s * 0.74) controlPoint:CGPointMake(s * 0.42, s * 0.5)]; [b stroke];
	} else if ([name isEqualToString:@"tag"]) {
		[p moveToPoint:CGPointMake(s * 0.2, s * 0.5)]; [p addLineToPoint:CGPointMake(s * 0.5, s * 0.2)];
		[p addLineToPoint:CGPointMake(s * 0.82, s * 0.2)]; [p addLineToPoint:CGPointMake(s * 0.82, s * 0.52)];
		[p addLineToPoint:CGPointMake(s * 0.52, s * 0.82)]; [p closePath]; [p stroke];
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.64, s * 0.28, s * 0.08, s * 0.08)] fill];
	} else if ([name isEqualToString:@"info"]) {
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(m, m, r, r)] stroke];
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.47, s * 0.3, s * 0.06, s * 0.06)] fill];
		[p moveToPoint:CGPointMake(s * 0.5, s * 0.45)]; [p addLineToPoint:CGPointMake(s * 0.5, s * 0.68)]; [p stroke];
	} else if ([name isEqualToString:@"star"]) {
		UIBezierPath *st = [UIBezierPath bezierPath];
		for (int i = 0; i < 10; i++) { CGFloat ang = M_PI_2 + i * M_PI / 5; CGFloat rr = (i % 2 == 0) ? r / 2 : r / 4.2; CGPoint pt = CGPointMake(s / 2 + rr * cos(ang), s / 2 - rr * sin(ang)); if (i == 0) [st moveToPoint:pt]; else [st addLineToPoint:pt]; }
		[st closePath]; [st stroke];
	} else if ([name isEqualToString:@"clock"]) {
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(m, m, r, r)] stroke];
		[p moveToPoint:CGPointMake(s * 0.5, s * 0.32)]; [p addLineToPoint:CGPointMake(s * 0.5, s * 0.52)]; [p addLineToPoint:CGPointMake(s * 0.64, s * 0.6)]; [p stroke];
	} else if ([name isEqualToString:@"label"]) {
		[p moveToPoint:CGPointMake(m, s * 0.28)]; [p addLineToPoint:CGPointMake(s * 0.6, s * 0.28)]; [p addLineToPoint:CGPointMake(s * 0.82, s * 0.5)];
		[p addLineToPoint:CGPointMake(s * 0.6, s * 0.72)]; [p addLineToPoint:CGPointMake(m, s * 0.72)]; [p closePath]; [p stroke];
	} else if ([name isEqualToString:@"send"]) {
		[p moveToPoint:CGPointMake(m, s * 0.5)]; [p addLineToPoint:CGPointMake(s - m, s * 0.2)]; [p addLineToPoint:CGPointMake(s * 0.55, s - m)];
		[p addLineToPoint:CGPointMake(s * 0.45, s * 0.58)]; [p closePath]; [p stroke];
	} else if ([name isEqualToString:@"doc"]) {
		[p moveToPoint:CGPointMake(s * 0.28, m)]; [p addLineToPoint:CGPointMake(s * 0.62, m)]; [p addLineToPoint:CGPointMake(s * 0.74, s * 0.3)];
		[p addLineToPoint:CGPointMake(s * 0.74, s - m)]; [p addLineToPoint:CGPointMake(s * 0.28, s - m)]; [p closePath]; [p stroke];
	} else if ([name isEqualToString:@"trash"]) {
		[p moveToPoint:CGPointMake(s * 0.28, s * 0.3)]; [p addLineToPoint:CGPointMake(s * 0.3, s * 0.8)]; [p addLineToPoint:CGPointMake(s * 0.7, s * 0.8)]; [p addLineToPoint:CGPointMake(s * 0.72, s * 0.3)]; [p stroke];
		[p moveToPoint:CGPointMake(s * 0.2, s * 0.3)]; [p addLineToPoint:CGPointMake(s * 0.8, s * 0.3)]; [p stroke];
		UIBezierPath *lid = [UIBezierPath bezierPath]; [lid moveToPoint:CGPointMake(s * 0.4, s * 0.3)]; [lid addLineToPoint:CGPointMake(s * 0.42, s * 0.2)]; [lid addLineToPoint:CGPointMake(s * 0.58, s * 0.2)]; [lid addLineToPoint:CGPointMake(s * 0.6, s * 0.3)]; [lid stroke];
	} else if ([name isEqualToString:@"mail"]) {
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(m, s * 0.26, r, s * 0.48) cornerRadius:s * 0.05] stroke];
		[p moveToPoint:CGPointMake(m, s * 0.3)]; [p addLineToPoint:CGPointMake(s * 0.5, s * 0.55)]; [p addLineToPoint:CGPointMake(s - m, s * 0.3)]; [p stroke];
	} else if ([name isEqualToString:@"cog"]) {
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.38, s * 0.38, s * 0.24, s * 0.24)] stroke];
		for (int i = 0; i < 8; i++) { CGFloat a = i * M_PI / 4; [p moveToPoint:CGPointMake(s / 2 + r * 0.5 * cos(a), s / 2 + r * 0.5 * sin(a))]; [p addLineToPoint:CGPointMake(s / 2 + r * 0.62 * cos(a), s / 2 + r * 0.62 * sin(a))]; } [p stroke];
	} else {
		[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(m, m, r, r)] stroke];
	}
	UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return img;
}

@implementation GMDrawerView {
	NSString *_currentKey;
	UIScrollView *_scroll;
}

- (instancetype)initWithFrame:(CGRect)frame currentKey:(NSString *)key {
	if ((self = [super initWithFrame:frame])) {
		_currentKey = [key copy];
		GMGlassView *panel = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:0];
		panel.frame = self.bounds; panel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
		[self addSubview:panel];
		self.backgroundColor = [UIColor clearColor];
		_scroll = [[UIScrollView alloc] initWithFrame:self.bounds];
		_scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
		_scroll.showsVerticalScrollIndicator = NO;
		[self addSubview:_scroll];
		[self build];
	}
	return self;
}

- (void)build {
	CGFloat W = self.bounds.size.width, y = GMTopInset() + 14;
	UIImageView *logo = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"logo_4s"]];
	logo.frame = CGRectMake(18, y, 30, 30); logo.contentMode = UIViewContentModeScaleAspectFit;
	[_scroll addSubview:logo];
	UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(56, y - 2, W - 70, 32)];
	title.text = @"Gmail 4S"; title.font = GMMedium(22); title.textColor = GMHex(0x5F6368); title.backgroundColor = [UIColor clearColor];
	[_scroll addSubview:title];
	y += 48;

	// rows: key, icon, title, section-divider-before
	NSArray *rows = @[
		@[@"inbox", @"inbox", GMT(@"allInboxes"), @"1"],
		@[@"primary", @"inbox", GMT(@"primary"), @"0"],
		@[@"social", @"people", GMT(@"social"), @"0"],
		@[@"promotions", @"tag", GMT(@"promotions"), @"0"],
		@[@"updates", @"info", GMT(@"updates"), @"0"],
		@[@"starred", @"star", GMT(@"starred"), @"1"],
		@[@"snoozed", @"clock", GMT(@"snoozed"), @"0"],
		@[@"important", @"label", GMT(@"important"), @"0"],
		@[@"sent", @"send", GMT(@"sent"), @"1"],
		@[@"drafts", @"doc", GMT(@"drafts"), @"0"],
		@[@"spam", @"info", GMT(@"spam"), @"0"],
		@[@"trash", @"trash", GMT(@"trash"), @"0"],
		@[@"allmail", @"mail", GMT(@"allMail"), @"0"],
	];
	for (NSArray *r in rows) {
		NSString *key = r[0];
		if ([r[3] isEqualToString:@"1"] && y > GMTopInset() + 62) {
			UIView *line = [[UIView alloc] initWithFrame:CGRectMake(16, y + 4, W - 32, 1)];
			line.backgroundColor = GMHairline(); [_scroll addSubview:line];
			y += 12;
		}
		UIControl *row = [[UIControl alloc] initWithFrame:CGRectMake(8, y, W - 16, 46)];
		row.tag = [rows indexOfObject:r];
		[row addTarget:self action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
		BOOL sel = [key isEqualToString:_currentKey];
		if (sel) {
			UIImageView *hl = [[UIImageView alloc] initWithImage:[GMStyle glass:GMGlassPink radius:22 height:44 pressed:NO]];
			hl.frame = CGRectMake(0, 1, W - 16, 44); [row addSubview:hl];
		}
		UIColor *tint = sel ? GMHex(0xC5221F) : GMHex(0x5F6368);
		UIImageView *ic = [[UIImageView alloc] initWithImage:LineIcon(r[1], 24, tint)];
		ic.frame = CGRectMake(16, 11, 24, 24); [row addSubview:ic];
		UILabel *lb = [[UILabel alloc] initWithFrame:CGRectMake(54, 0, W - 80, 46)];
		lb.text = r[2]; lb.font = sel ? GMMedium(16) : GMFont(16); lb.textColor = sel ? GMHex(0xC5221F) : GMInk(); lb.backgroundColor = [UIColor clearColor];
		[row addSubview:lb];
		objc_setAssociatedObject(row, "box", ({ GMMailbox *b = [[GMMailbox alloc] init]; b.key = key; b; }), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		objc_setAssociatedObject(row, "title", r[2], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
		[_scroll addSubview:row];
		y += 48;
	}
	UIView *line = [[UIView alloc] initWithFrame:CGRectMake(16, y + 4, W - 32, 1)];
	line.backgroundColor = GMHairline(); [_scroll addSubview:line]; y += 14;
	UIControl *set = [[UIControl alloc] initWithFrame:CGRectMake(8, y, W - 16, 46)];
	[set addTarget:self action:@selector(settings) forControlEvents:UIControlEventTouchUpInside];
	UIImageView *ci = [[UIImageView alloc] initWithImage:LineIcon(@"cog", 24, GMHex(0x5F6368))]; ci.frame = CGRectMake(16, 11, 24, 24); [set addSubview:ci];
	UILabel *sl = [[UILabel alloc] initWithFrame:CGRectMake(54, 0, W - 80, 46)]; sl.text = GMT(@"settings"); sl.font = GMFont(16); sl.textColor = GMInk(); sl.backgroundColor = [UIColor clearColor]; [set addSubview:sl];
	[_scroll addSubview:set];
	y += 60;
	_scroll.contentSize = CGSizeMake(W, y);
}

- (void)tap:(UIControl *)row {
	GMMailbox *box = objc_getAssociatedObject(row, "box");
	NSString *title = objc_getAssociatedObject(row, "title");
	if (self.onSelect) self.onSelect(box, title);
}
- (void)settings { if (self.onSettings) self.onSettings(); }

@end
