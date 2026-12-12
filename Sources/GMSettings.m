#import "GMSettings.h"
#import "GMStrings.h"
#import "GMAccount.h"
#import "GMImap.h"

@implementation GMSettings {
	UIScrollView *_scroll;
}

- (void)loadView {
	[super loadView];
	CGFloat W = self.body.bounds.size.width, top = GMTopInset();
	GMGlassView *bar = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:24];
	bar.frame = CGRectMake(10, top + 6, W - 20, 46); bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	UIButton *back = [UIButton buttonWithType:UIButtonTypeCustom];
	[back setTitle:@"←" forState:UIControlStateNormal]; [back setTitleColor:GMInk() forState:UIControlStateNormal];
	back.titleLabel.font = [UIFont systemFontOfSize:20]; back.frame = CGRectMake(4, 3, 42, 40);
	[back addTarget:self action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];
	[bar addSubview:back];
	UILabel *t = [[UILabel alloc] initWithFrame:CGRectMake(50, 0, W - 100, 46)];
	t.text = GMT(@"settings"); t.font = GMMedium(17); t.textColor = GMInk(); t.backgroundColor = [UIColor clearColor];
	[bar addSubview:t];
	[self.body addSubview:bar];

	_scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, top + 58, W, self.body.bounds.size.height - top - 58)];
	_scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[self.body addSubview:_scroll];
	[self build];
}

- (void)build {
	for (UIView *v in [_scroll.subviews copy]) [v removeFromSuperview];
	CGFloat W = _scroll.bounds.size.width, y = 10;
	GMAccount *a = [GMAccount shared];
	// account card
	GMGlassView *acc = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:20];
	acc.frame = CGRectMake(10, y, W - 20, 84); acc.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	UIImageView *av = [[UIImageView alloc] initWithImage:[GMStyle avatar:a.displayName diameter:56]];
	av.frame = CGRectMake(14, 14, 56, 56); [acc addSubview:av];
	UILabel *nm = [[UILabel alloc] initWithFrame:CGRectMake(82, 18, W - 110, 24)]; nm.font = GMMedium(18); nm.textColor = GMInk(); nm.backgroundColor = [UIColor clearColor]; nm.text = a.displayName; [acc addSubview:nm];
	UILabel *em = [[UILabel alloc] initWithFrame:CGRectMake(82, 44, W - 110, 20)]; em.font = GMFont(14); em.textColor = GMSub(); em.backgroundColor = [UIColor clearColor]; em.text = a.email; [acc addSubview:em];
	[_scroll addSubview:acc]; y += 96;

	// language row
	GMGlassView *lang = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:18];
	lang.frame = CGRectMake(10, y, W - 20, 52); lang.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	UILabel *ll = [[UILabel alloc] initWithFrame:CGRectMake(16, 0, 160, 52)]; ll.font = GMFont(16); ll.textColor = GMInk(); ll.backgroundColor = [UIColor clearColor]; ll.text = GMT(@"language"); [lang addSubview:ll];
	UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"EN", @"RU"]];
	seg.frame = CGRectMake(W - 20 - 130, 10, 116, 32); seg.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
	seg.selectedSegmentIndex = [[GMLang current] isEqualToString:@"ru"] ? 1 : 0;
	[seg addTarget:self action:@selector(langChanged:) forControlEvents:UIControlEventValueChanged];
	[lang addSubview:seg];
	[_scroll addSubview:lang]; y += 64;

	// sign out
	UIButton *out = GMButton(nil, nil, GMGlassPink, 52, self, @selector(signOut));
	[out setTitle:GMT(@"signOut") forState:UIControlStateNormal];
	[out setTitleColor:GMRed() forState:UIControlStateNormal];
	out.titleLabel.font = GMMedium(17);
	out.frame = CGRectMake(10, y, W - 20, 52); out.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	[_scroll addSubview:out]; y += 72;

	UILabel *about = [[UILabel alloc] initWithFrame:CGRectMake(20, y, W - 40, 40)];
	about.numberOfLines = 2; about.font = GMFont(12.5); about.textColor = GMSub(); about.textAlignment = NSTextAlignmentCenter; about.backgroundColor = [UIColor clearColor];
	about.text = @"Gmail4S 0.1.0\nIMAP / SMTP · iOS 6+";
	[_scroll addSubview:about]; y += 56;
	_scroll.contentSize = CGSizeMake(W, y);
}

- (void)reloadTexts { [self build]; }
- (void)langChanged:(UISegmentedControl *)s { [GMLang setCurrent:s.selectedSegmentIndex == 1 ? @"ru" : @"en"]; }
- (void)goBack { [self.navigationController popViewControllerAnimated:YES]; }
- (void)signOut {
	GMConfirm(GMT(@"signOutConfirm"), GMT(@"signOut"), ^{
		[[GMImap shared] disconnect];
		[[GMAccount shared] signOut];
		GMShowLogin();
	});
}

@end
