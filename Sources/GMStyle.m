#import "GMStyle.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

NSString *const GMStyleDidChangeNotification = @"GMStyleDidChange";

BOOL GMIsIOS7(void) {
	static BOOL v; static dispatch_once_t o;
	dispatch_once(&o, ^{ v = [[[UIDevice currentDevice] systemVersion] compare:@"7.0" options:NSNumericSearch] != NSOrderedAscending; });
	return v;
}
CGFloat GMTopInset(void) { return GMIsIOS7() ? 20 : 0; }

UIColor *GMBg(void)       { return GMHex(0xF6F7F9); }
UIColor *GMInk(void)      { return GMHex(0x202124); }
UIColor *GMSub(void)      { return GMHex(0x5F6368); }
UIColor *GMBlue(void)     { return GMHex(0x4285F4); }
UIColor *GMRed(void)      { return GMHex(0xEA4335); }
UIColor *GMGreen(void)    { return GMHex(0x34A853); }
UIColor *GMYellow(void)   { return GMHex(0xFBBC04); }
UIColor *GMHairline(void) { return [UIColor colorWithWhite:0 alpha:0.09]; }

UIFont *GMFont(CGFloat s)   { return [UIFont fontWithName:@"HelveticaNeue" size:s] ?: [UIFont systemFontOfSize:s]; }
UIFont *GMMedium(CGFloat s) { return [UIFont fontWithName:@"HelveticaNeue-Medium" size:s] ?: [UIFont systemFontOfSize:s]; }
UIFont *GMBold(CGFloat s)   { return [UIFont fontWithName:@"HelveticaNeue-Bold" size:s] ?: [UIFont boldSystemFontOfSize:s]; }

static void GMGrad(CGContextRef ctx, CGRect r, NSArray *colors, NSArray *locs) {
	CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
	NSMutableArray *cg = [NSMutableArray array];
	for (UIColor *c in colors) [cg addObject:(__bridge id)c.CGColor];
	CGFloat l[8]; for (NSUInteger i = 0; i < locs.count && i < 8; i++) l[i] = [[locs objectAtIndex:i] floatValue];
	CGGradientRef g = CGGradientCreateWithColors(sp, (__bridge CFArrayRef)cg, locs ? l : NULL);
	CGContextSaveGState(ctx);
	CGContextClipToRect(ctx, r);
	CGContextDrawLinearGradient(ctx, g, CGPointMake(r.origin.x, CGRectGetMinY(r)), CGPointMake(r.origin.x, CGRectGetMaxY(r)), 0);
	CGContextRestoreGState(ctx);
	CGGradientRelease(g); CGColorSpaceRelease(sp);
}

UIColor *GMAvatarColor(NSString *name) {
	static const NSUInteger pal[] = {0xDB4437, 0x4285F4, 0x0F9D58, 0xAB47BC, 0xF4511E, 0x00ACC1, 0xFF7043, 0x9E69AF,
		0x5C6BC0, 0x039BE5, 0x00897B, 0x7CB342, 0xE4C441, 0xC0CA33, 0xF09300, 0xF4511E, 0x6D4C41, 0x757575};
	NSUInteger h = 0;
	for (NSUInteger i = 0; i < name.length; i++) h = h * 31 + [name characterAtIndex:i];
	return GMHex(pal[h % (sizeof(pal) / sizeof(pal[0]))]);
}

@implementation GMStyle

+ (UIImage *)backgroundForSize:(CGSize)size {
	if (size.width < 1 || size.height < 1) return nil;
	UIGraphicsBeginImageContextWithOptions(size, YES, 0);
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	GMGrad(ctx, CGRectMake(0, 0, size.width, size.height),
		[NSArray arrayWithObjects:GMHex(0xFBFCFD), GMHex(0xEDEFF3), nil], nil);
	// faint cool sheen top-left
	CGColorSpaceRef sp = CGColorSpaceCreateDeviceRGB();
	NSArray *cg = [NSArray arrayWithObjects:(__bridge id)[UIColor colorWithWhite:1 alpha:0.6].CGColor, (__bridge id)[UIColor colorWithWhite:1 alpha:0].CGColor, nil];
	CGGradientRef g = CGGradientCreateWithColors(sp, (__bridge CFArrayRef)cg, NULL);
	CGContextDrawRadialGradient(ctx, g, CGPointMake(size.width * 0.2, size.height * 0.1), 0, CGPointMake(size.width * 0.2, size.height * 0.1), size.width * 0.9, kCGGradientDrawsBeforeStartLocation);
	CGGradientRelease(g); CGColorSpaceRelease(sp);
	UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return img;
}

+ (UIImage *)glass:(GMGlass)glass radius:(CGFloat)radius height:(CGFloat)h pressed:(BOOL)pressed {
	CGFloat w = radius * 2 + 6;
	CGFloat cap = radius + 2;
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0);
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	CGRect r = CGRectMake(1, 1, w - 2, h - 2);
	UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:radius];
	// soft drop shadow
	CGContextSaveGState(ctx);
	CGContextSetShadowWithColor(ctx, CGSizeMake(0, 1.5), 4, [UIColor colorWithWhite:0 alpha:glass == GMGlassBlue ? 0.35 : 0.18].CGColor);
	[[UIColor whiteColor] setFill];
	[body fill];
	CGContextRestoreGState(ctx);
	CGContextSaveGState(ctx);
	[body addClip];
	switch (glass) {
		case GMGlassBlue:
			GMGrad(ctx, r, pressed
				? [NSArray arrayWithObjects:GMHex(0x3B74D0), GMHex(0x5A86E0), nil]
				: [NSArray arrayWithObjects:GMHex(0x8AB4FF), GMHex(0x5A86E0), GMHex(0x4477D6), nil], nil);
			break;
		case GMGlassGrey:
			GMGrad(ctx, r, [NSArray arrayWithObjects:GMHex(0xFFFFFF), GMHex(0xEDEFF2), nil], nil);
			break;
		case GMGlassPink:
			GMGrad(ctx, r, [NSArray arrayWithObjects:GMHex(0xFCEEF0), GMHex(0xFBE3E7), nil], nil);
			break;
		default: // clear frosted
			[[UIColor colorWithWhite:1 alpha:pressed ? 0.95 : 0.82] setFill];
			CGContextFillRect(ctx, r);
			break;
	}
	// top sheen
	CGRect sheen = CGRectMake(r.origin.x, r.origin.y, r.size.width, r.size.height * 0.5);
	GMGrad(ctx, sheen, [NSArray arrayWithObjects:[UIColor colorWithWhite:1 alpha:glass == GMGlassBlue ? 0.45 : 0.6], [UIColor colorWithWhite:1 alpha:0.0], nil], nil);
	CGContextRestoreGState(ctx);
	// border
	UIColor *border = glass == GMGlassBlue ? [UIColor colorWithRed:0.18 green:0.36 blue:0.75 alpha:1] : [UIColor colorWithWhite:1 alpha:0.9];
	[border setStroke]; body.lineWidth = 1; [body stroke];
	if (glass != GMGlassBlue) {
		[GMHairline() setStroke];
		UIBezierPath *in2 = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(r, 0.5, 0.5) cornerRadius:radius - 0.5];
		in2.lineWidth = 0.5; [in2 stroke];
	}
	UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return [img resizableImageWithCapInsets:UIEdgeInsetsMake(cap, cap, cap, cap)];
}

+ (UIImage *)avatar:(NSString *)name diameter:(CGFloat)d {
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0);
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	UIColor *base = GMAvatarColor(name ?: @"?");
	CGRect r = CGRectMake(0, 0, d, d);
	[[UIBezierPath bezierPathWithOvalInRect:r] addClip];
	CGFloat hh, ss, bb, aa; [base getHue:&hh saturation:&ss brightness:&bb alpha:&aa];
	UIColor *top = [UIColor colorWithHue:hh saturation:ss * 0.9 brightness:MIN(1, bb * 1.15) alpha:1];
	GMGrad(ctx, r, [NSArray arrayWithObjects:top, base, nil], nil);
	NSString *ch = @"?";
	NSString *trimmed = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if (trimmed.length) ch = [[trimmed substringToIndex:1] uppercaseString];
	UIFont *f = GMMedium(d * 0.46);
	CGSize ts = [ch sizeWithFont:f];
	[[UIColor whiteColor] set];
	[ch drawAtPoint:CGPointMake((d - ts.width) / 2, (d - ts.height) / 2) withFont:f];
	UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return img;
}

// registrable domain for a sender address, or nil for generic mail providers
static NSString *GMSenderDomain(NSString *email) {
	if (![email isKindOfClass:[NSString class]]) return nil;
	NSRange at = [email rangeOfString:@"@" options:NSBackwardsSearch];
	if (at.location == NSNotFound) return nil;
	NSString *host = [[email substringFromIndex:at.location + 1] lowercaseString];
	host = [host stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" >\""]];
	NSArray *labels = [host componentsSeparatedByString:@"."];
	if (labels.count < 2) return nil;
	NSString *reg = [[labels subarrayWithRange:NSMakeRange(labels.count - 2, 2)] componentsJoinedByString:@"."];
	static NSSet *generic;
	static dispatch_once_t o; dispatch_once(&o, ^{ generic = [NSSet setWithObjects:
		@"gmail.com", @"googlemail.com", @"yahoo.com", @"outlook.com", @"hotmail.com", @"live.com",
		@"icloud.com", @"me.com", @"mail.ru", @"yandex.ru", @"proton.me", @"protonmail.com", nil]; });
	if ([generic containsObject:reg]) return nil;
	return reg;
}

+ (UIImage *)circleImage:(UIImage *)src diameter:(CGFloat)d {
	if (!src) return nil;
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0);
	CGRect r = CGRectMake(0, 0, d, d);
	[[UIColor whiteColor] setFill];
	[[UIBezierPath bezierPathWithOvalInRect:r] fill];
	[[UIBezierPath bezierPathWithOvalInRect:r] addClip];
	// draw favicon centred at ~68% so it reads as a logo on a white disc
	CGFloat inset = d * 0.16;
	[src drawInRect:CGRectInset(r, inset, inset)];
	UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return img;
}

+ (void)faviconForEmail:(NSString *)email diameter:(CGFloat)d completion:(void (^)(UIImage *))done {
	static NSCache *mem; static dispatch_once_t o; dispatch_once(&o, ^{ mem = [[NSCache alloc] init]; });
	NSString *domain = GMSenderDomain(email);
	if (!domain) { if (done) done(nil); return; }
	NSString *ckey = [NSString stringWithFormat:@"%@#%.0f", domain, d];
	id cached = [mem objectForKey:ckey];
	if (cached) { if (done) done(cached == [NSNull null] ? nil : cached); return; }
	NSString *dir = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
	NSString *path = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"gm-fav-%@.png", domain]];
	NSData *disk = [NSData dataWithContentsOfFile:path];
	if (disk.length) {
		UIImage *img = [GMStyle circleImage:[UIImage imageWithData:disk] diameter:d];
		[mem setObject:(img ?: (id)[NSNull null]) forKey:ckey];
		if (done) done(img); return;
	}
	NSString *urlStr = [NSString stringWithFormat:@"https://www.google.com/s2/favicons?sz=64&domain=%@", domain];
	NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:urlStr] cachePolicy:NSURLRequestReturnCacheDataElseLoad timeoutInterval:8];
	[NSURLConnection sendAsynchronousRequest:req queue:[NSOperationQueue mainQueue] completionHandler:^(NSURLResponse *resp, NSData *data, NSError *err) {
		UIImage *rawImg = data.length ? [UIImage imageWithData:data] : nil;
		// a real site icon is 32–64px; the generic fallback globe is tiny — skip it
		if (rawImg && rawImg.size.width >= 24) {
			[data writeToFile:path atomically:YES];
			UIImage *img = [GMStyle circleImage:rawImg diameter:d];
			[mem setObject:(img ?: (id)[NSNull null]) forKey:ckey];
			if (done) done(img);
		} else {
			[mem setObject:[NSNull null] forKey:ckey];
			if (done) done(nil);
		}
	}];
}

+ (UIImage *)badge:(NSString *)text color:(UIColor *)color {
	UIFont *f = GMBold(11);
	CGSize ts = [text sizeWithFont:f];
	CGFloat h = 18, w = MAX(h, ts.width + 12);
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0);
	[color setFill];
	[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, w, h) cornerRadius:h / 2] fill];
	[[UIColor whiteColor] set];
	[text drawAtPoint:CGPointMake((w - ts.width) / 2, (h - ts.height) / 2) withFont:f];
	UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return img;
}

@end

@implementation GMGlassView {
	UIImageView *_bg;
	UIVisualEffectView *_blur;   // real frosted glass on iOS 8+
	UIView *_sheen;
}
- (instancetype)initWithGlass:(GMGlass)glass radius:(CGFloat)radius {
	if ((self = [super initWithFrame:CGRectZero])) {
		_glass = glass; _radius = radius;
		self.backgroundColor = [UIColor clearColor];
		if ([UIVisualEffectView class] && (glass == GMGlassClear || glass == GMGlassGrey)) {
			UIBlurEffect *fx = [UIBlurEffect effectWithStyle:UIBlurEffectStyleExtraLight];
			_blur = [[UIVisualEffectView alloc] initWithEffect:fx];
			_blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
			_blur.userInteractionEnabled = NO;
			_blur.clipsToBounds = YES;
			[self addSubview:_blur];
			// top sheen for the "liquid" highlight
			_sheen = [[UIView alloc] init];
			_sheen.backgroundColor = [UIColor colorWithWhite:1 alpha:0.35];
			_sheen.userInteractionEnabled = NO;
			[_blur.contentView addSubview:_sheen];
		}
		_bg = [[UIImageView alloc] init];
		_bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
		_bg.hidden = (_blur != nil);
		[self addSubview:_bg];
	}
	return self;
}
- (void)layoutSubviews {
	[super layoutSubviews];
	_bg.frame = self.bounds;
	if (_blur) {
		_blur.frame = self.bounds;
		_blur.layer.cornerRadius = _radius;
		_blur.layer.borderWidth = 0.75;
		_blur.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.85].CGColor;
		_sheen.frame = CGRectMake(0, 0, self.bounds.size.width, MAX(1, self.bounds.size.height * 0.42));
	} else {
		_bg.image = [GMStyle glass:_glass radius:_radius height:MAX(2, self.bounds.size.height) pressed:NO];
	}
}

- (void)setRadius:(CGFloat)r { _radius = r; [self setNeedsLayout]; }
- (void)setGlass:(GMGlass)g { _glass = g; [self setNeedsLayout]; }
@end

UIButton *GMButton(NSString *title, NSString *subtitle, GMGlass glass, CGFloat height, id target, SEL action) {
	UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
	CGFloat radius = MIN(height / 2, 26);
	[b setBackgroundImage:[GMStyle glass:glass radius:radius height:height pressed:NO] forState:UIControlStateNormal];
	[b setBackgroundImage:[GMStyle glass:glass radius:radius height:height pressed:YES] forState:UIControlStateHighlighted];
	BOOL light = glass == GMGlassBlue;
	UIColor *ink = light ? [UIColor whiteColor] : GMInk();
	if (subtitle.length) {
		// Bilingual EN (bold) + RU (lighter) stacked, as on the sign-in mock-up.
		UILabel *t = [[UILabel alloc] init];
		t.text = title; t.font = GMBold(17); t.textColor = ink; t.backgroundColor = [UIColor clearColor]; t.textAlignment = NSTextAlignmentCenter;
		UILabel *s = [[UILabel alloc] init];
		s.text = subtitle; s.font = GMFont(13); s.textColor = light ? [UIColor colorWithWhite:1 alpha:0.9] : GMSub(); s.backgroundColor = [UIColor clearColor]; s.textAlignment = NSTextAlignmentCenter;
		t.tag = 101; s.tag = 102;
		t.frame = CGRectMake(0, height * 0.14, 100, height * 0.42);
		s.frame = CGRectMake(0, height * 0.54, 100, height * 0.34);
		t.autoresizingMask = s.autoresizingMask = UIViewAutoresizingFlexibleWidth;
		[b addSubview:t]; [b addSubview:s];
	} else {
		[b setTitle:title forState:UIControlStateNormal];
		[b setTitleColor:ink forState:UIControlStateNormal];
		b.titleLabel.font = GMMedium(17);
	}
	if (light) {
		b.titleLabel.shadowColor = [UIColor colorWithWhite:0 alpha:0.25];
		b.titleLabel.shadowOffset = CGSizeMake(0, -1);
	}
	b.frame = CGRectMake(0, 0, 120, height);
	if (target && action) [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
	return b;
}
