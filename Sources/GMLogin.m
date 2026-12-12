#import "GMLogin.h"
#import "GMStrings.h"
#import "GMAccount.h"
#import "GMImap.h"

@implementation GMLogin {
	UIScrollView *_scroll;
	UIImageView *_g;
	UILabel *_titleEN, *_titleRU, *_subEN, *_subRU;
	GMGlassView *_fieldBox;
	UITextField *_email, *_password;
	UIButton *_link1, *_link2, *_next, *_langBtn;
	UILabel *_hint;
	UIActivityIndicatorView *_spin;
	BOOL _pwStep;
	CGFloat _kb;
}

// Bilingual two-line label (EN bold on top, RU grey under).
static UILabel *BiLabel(void) {
	UILabel *l = [[UILabel alloc] init];
	l.numberOfLines = 2;
	l.textAlignment = NSTextAlignmentCenter;
	l.backgroundColor = [UIColor clearColor];
	return l;
}
static void SetBi(UILabel *l, NSString *en, NSString *ru, UIFont *fe, UIFont *fr, UIColor *ce, UIColor *cr) {
	NSMutableAttributedString *a = [[NSMutableAttributedString alloc] init];
	[a appendAttributedString:[[NSAttributedString alloc] initWithString:en attributes:@{NSFontAttributeName: fe, NSForegroundColorAttributeName: ce}]];
	[a appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\n" stringByAppendingString:ru] attributes:@{NSFontAttributeName: fr, NSForegroundColorAttributeName: cr}]];
	if ([l respondsToSelector:@selector(setAttributedText:)]) l.attributedText = a;
	else l.text = [NSString stringWithFormat:@"%@\n%@", en, ru];
}

- (void)loadView {
	[super loadView];
	_scroll = [[UIScrollView alloc] initWithFrame:self.body.bounds];
	_scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	_scroll.alwaysBounceVertical = YES;
	[self.body addSubview:_scroll];
	UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissKb)];
	tap.cancelsTouchesInView = NO;
	[_scroll addGestureRecognizer:tap];

	_g = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"logo_g"]];
	_g.contentMode = UIViewContentModeScaleAspectFit;
	[_scroll addSubview:_g];
	_titleEN = BiLabel(); [_scroll addSubview:_titleEN];
	_subEN = BiLabel(); [_scroll addSubview:_subEN];

	_fieldBox = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:26];
	_email = [[UITextField alloc] init];
	_email.font = GMMedium(18); _email.keyboardType = UIKeyboardTypeEmailAddress;
	_email.autocapitalizationType = UITextAutocapitalizationTypeNone; _email.autocorrectionType = UITextAutocorrectionTypeNo;
	_email.delegate = self; _email.returnKeyType = UIReturnKeyNext;
	[_fieldBox addSubview:_email];
	_password = [[UITextField alloc] init];
	_password.font = GMMedium(18); _password.secureTextEntry = YES; _password.autocapitalizationType = UITextAutocapitalizationTypeNone;
	_password.autocorrectionType = UITextAutocorrectionTypeNo; _password.delegate = self; _password.returnKeyType = UIReturnKeyGo;
	_password.hidden = YES;
	[_fieldBox addSubview:_password];
	[_scroll addSubview:_fieldBox];

	_link1 = [UIButton buttonWithType:UIButtonTypeCustom];
	_link1.titleLabel.numberOfLines = 2; _link1.titleLabel.textAlignment = NSTextAlignmentCenter;
	[_link1 addTarget:self action:@selector(link1) forControlEvents:UIControlEventTouchUpInside];
	[_scroll addSubview:_link1];
	_link2 = GMButton(@"", @"", GMGlassGrey, 56, self, @selector(link2));
	[_scroll addSubview:_link2];
	_hint = [[UILabel alloc] init]; _hint.numberOfLines = 0; _hint.font = GMFont(13); _hint.textColor = GMSub(); _hint.backgroundColor = [UIColor clearColor]; _hint.textAlignment = NSTextAlignmentCenter; _hint.hidden = YES;
	[_scroll addSubview:_hint];

	_next = GMButton(@"", @"", GMGlassBlue, 58, self, @selector(nextTapped));
	[_scroll addSubview:_next];
	_spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
	_spin.hidesWhenStopped = YES;
	[_next addSubview:_spin];

	_langBtn = GMButton(@"", @"", GMGlassClear, 48, self, @selector(toggleLang));
	[_scroll addSubview:_langBtn];
	[self reloadTexts];
}

- (void)viewDidLoad {
	[super viewDidLoad];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(kb:) name:UIKeyboardWillShowNotification object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(kb:) name:UIKeyboardWillHideNotification object:nil];
}

- (void)reloadTexts {
	SetBi(_titleEN, GMTen(@"signIn"), GMTru(@"signIn"), GMBold(30), GMMedium(22), GMInk(), GMSub());
	if (_pwStep) SetBi(_subEN, GMTen(@"appPassword"), GMTru(@"appPassword"), GMMedium(16), GMFont(15), GMSub(), GMSub());
	else SetBi(_subEN, GMTen(@"signInSub"), GMTru(@"signInSub"), GMMedium(16), GMFont(15), GMSub(), GMSub());
	_email.placeholder = [NSString stringWithFormat:@"%@", GMTen(@"emailOrPhone")];
	_password.placeholder = GMTen(@"passwordField");
	// link1 = Forgot email (step1) ; hidden in pw step
	NSMutableAttributedString *l1 = [[NSMutableAttributedString alloc] init];
	[l1 appendAttributedString:[[NSAttributedString alloc] initWithString:GMTen(@"forgotEmail") attributes:@{NSFontAttributeName: GMBold(16), NSForegroundColorAttributeName: GMBlue()}]];
	[l1 appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\n" stringByAppendingString:GMTru(@"forgotEmail")] attributes:@{NSFontAttributeName: GMFont(14), NSForegroundColorAttributeName: [GMBlue() colorWithAlphaComponent:0.7]}]];
	if ([_link1.titleLabel respondsToSelector:@selector(setAttributedText:)]) [_link1 setAttributedTitle:l1 forState:UIControlStateNormal];
	else [_link1 setTitle:GMTen(@"forgotEmail") forState:UIControlStateNormal];
	// link2 = Create account (bilingual button)
	[self setBiButton:_link2 en:GMTen(@"createAccount") ru:GMTru(@"createAccount")];
	[self setBiButton:_next en:_pwStep ? GMTen(@"signIn") : GMTen(@"next") ru:_pwStep ? GMTru(@"signIn") : GMTru(@"next")];
	_hint.text = [NSString stringWithFormat:@"%@\n\n%@", GMTru(@"appPasswordHint"), GMTen(@"appPasswordHint")];
	[_langBtn setTitle:nil forState:UIControlStateNormal];
	[self setBiButton:_langBtn en:@"English (US) ⌄" ru:@"Русский"];
	_link1.hidden = _pwStep;
	_link2.hidden = _pwStep;
	_hint.hidden = !_pwStep;
	[self relayout];
}

- (void)setBiButton:(UIButton *)b en:(NSString *)en ru:(NSString *)ru {
	UILabel *t = (UILabel *)[b viewWithTag:101];
	UILabel *s = (UILabel *)[b viewWithTag:102];
	if (t) t.text = en;
	if (s) s.text = ru;
	if (!t) [b setTitle:en forState:UIControlStateNormal];
}

- (void)relayout {
	CGFloat W = _scroll.bounds.size.width;
	CGFloat y = 20 + GMTopInset();
	_g.frame = CGRectMake((W - 110) / 2, y, 110, 110);
	y += 124;
	_titleEN.frame = CGRectMake(20, y, W - 40, 58); y += 64;
	_subEN.frame = CGRectMake(24, y, W - 48, 44); y += 56;
	_fieldBox.frame = CGRectMake(20, y, W - 40, 58);
	_email.frame = _password.frame = CGRectMake(18, 0, _fieldBox.bounds.size.width - 54, 58);
	y += 72;
	if (!_pwStep) {
		_link1.frame = CGRectMake(20, y, W - 40, 44); y += 54;
		_link2.frame = CGRectMake((W - 200) / 2, y, 200, 56); y += 72;
	} else {
		CGSize hs = [_hint sizeThatFits:CGSizeMake(W - 48, 800)];
		_hint.frame = CGRectMake(24, y, W - 48, hs.height); y += hs.height + 12;
	}
	y = MAX(y, _scroll.bounds.size.height - 150);
	_next.frame = CGRectMake(20, y, W - 40, 58);
	_spin.center = CGPointMake(_next.bounds.size.width - 34, 29);
	y += 70;
	_langBtn.frame = CGRectMake(20, y, 150, 48);
	y += 60;
	_scroll.contentSize = CGSizeMake(W, MAX(y, _scroll.bounds.size.height + 1));
}

- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; [self relayout]; }

- (void)kb:(NSNotification *)n {
	BOOL show = [n.name isEqualToString:UIKeyboardWillShowNotification];
	CGRect e = [self.body convertRect:[[n.userInfo objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
	_kb = show ? MAX(0, self.body.bounds.size.height - e.origin.y) : 0;
	_scroll.contentInset = UIEdgeInsetsMake(0, 0, _kb, 0);
	if (show) [_scroll scrollRectToVisible:CGRectInset(_next.frame, 0, -16) animated:YES];
}
- (void)dismissKb { [self.view endEditing:YES]; }

- (BOOL)textFieldShouldReturn:(UITextField *)tf { [self nextTapped]; return NO; }

- (void)toggleLang { [GMLang setCurrent:[[GMLang current] isEqualToString:@"ru"] ? @"en" : @"ru"]; }
- (void)link1 { [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://accounts.google.com/signin/recovery"]]; }
- (void)link2 { [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://accounts.google.com/signup"]]; }

- (void)busy:(BOOL)b { _next.enabled = !b; if (b) [_spin startAnimating]; else [_spin stopAnimating]; }

- (void)nextTapped {
	[self dismissKb];
	if (!_pwStep) {
		NSString *em = [_email.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
		if ([em rangeOfString:@"@"].location == NSNotFound) { [_email becomeFirstResponder]; return; }
		_pwStep = YES;
		_email.hidden = YES; _password.hidden = NO;
		[self reloadTexts];
		[_password becomeFirstResponder];
		return;
	}
	NSString *pw = _password.text;
	if (pw.length < 6) { [_password becomeFirstResponder]; return; }
	[[GMAccount shared] setEmail:_email.text password:pw];
	[self busy:YES];
	__weak GMLogin *weakSelf = self;
	[[GMImap shared] login:^(BOOL ok, NSString *err) {
		GMLogin *s = weakSelf;
		[s busy:NO];
		if (ok) { if (s.onLogin) s.onLogin(); return; }
		[[GMAccount shared] signOut];
		BOOL tls = [err rangeOfString:@"tls"].location != NSNotFound || [err rangeOfString:@"ssl"].location != NSNotFound || [err rangeOfString:@"secure"].location != NSNotFound;
		GMAlert(GMT(@"error"), tls ? GMT(@"tlsFailed") : GMT(@"loginFailed"));
	}];
}

@end
