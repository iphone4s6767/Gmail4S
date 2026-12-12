#import "GMCompose.h"
#import "GMStrings.h"
#import "GMAccount.h"
#import "GMSmtp.h"
#import "GMImap.h"

@implementation GMCompose {
	UIScrollView *_scroll;
	GMGlassView *_bar;
	UITextField *_to, *_subject;
	UILabel *_from;
	UITextView *_body;
	UIActivityIndicatorView *_spin;
	GMMessage *_src;
	BOOL _forward;
}

- (instancetype)initReplyTo:(GMMessage *)m forward:(BOOL)forward {
	if ((self = [super initWithNibName:nil bundle:nil])) { _src = m; _forward = forward; }
	return self;
}

- (void)loadView {
	[super loadView];
	CGFloat W = self.body.bounds.size.width, top = GMTopInset();
	_bar = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:24];
	_bar.frame = CGRectMake(10, top + 6, W - 20, 46); _bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	UIButton *x = [UIButton buttonWithType:UIButtonTypeCustom];
	[x setTitle:GMT(@"cancel") forState:UIControlStateNormal]; [x setTitleColor:GMInk() forState:UIControlStateNormal];
	x.titleLabel.font = GMMedium(16); x.frame = CGRectMake(10, 3, 90, 40); x.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
	[x addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
	[_bar addSubview:x];
	UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(100, 0, W - 240, 46)];
	title.text = GMT(@"compose"); title.font = GMMedium(16); title.textColor = GMSub(); title.textAlignment = NSTextAlignmentCenter; title.backgroundColor = [UIColor clearColor];
	title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	[_bar addSubview:title];
	// clearly labelled blue Send pill
	UIButton *send = [UIButton buttonWithType:UIButtonTypeCustom];
	[send setBackgroundImage:[GMStyle glass:GMGlassBlue radius:17 height:34 pressed:NO] forState:UIControlStateNormal];
	[send setBackgroundImage:[GMStyle glass:GMGlassBlue radius:17 height:34 pressed:YES] forState:UIControlStateHighlighted];
	[send setTitle:GMT(@"send") forState:UIControlStateNormal]; [send setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
	send.titleLabel.font = GMBold(15);
	send.frame = CGRectMake(W - 20 - 104, 6, 96, 34); send.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
	[send addTarget:self action:@selector(send) forControlEvents:UIControlEventTouchUpInside];
	[_bar addSubview:send];
	_spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
	_spin.center = CGPointMake(CGRectGetMidX(send.frame), CGRectGetMidY(send.frame)); _spin.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin; _spin.hidesWhenStopped = YES;
	[_bar addSubview:_spin];
	[self.body addSubview:_bar];

	_scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, top + 58, W, self.body.bounds.size.height - top - 58)];
	_scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[self.body addSubview:_scroll];

	GMGlassView *card = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:20];
	card.frame = CGRectMake(10, 6, W - 20, 150); card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	_to = [self fieldIn:card y:6 placeholder:GMT(@"to")]; _to.keyboardType = UIKeyboardTypeEmailAddress; _to.autocapitalizationType = UITextAutocapitalizationTypeNone;
	[self sepIn:card y:49];
	_from = [[UILabel alloc] initWithFrame:CGRectMake(16, 50, W - 52, 44)];
	_from.font = GMFont(15); _from.textColor = GMSub(); _from.backgroundColor = [UIColor clearColor];
	_from.text = [NSString stringWithFormat:@"%@ %@", GMT(@"from"), [GMAccount shared].email];
	[card addSubview:_from];
	[self sepIn:card y:93];
	_subject = [self fieldIn:card y:94 placeholder:GMT(@"subject")];
	[_scroll addSubview:card];

	_body = [[UITextView alloc] initWithFrame:CGRectMake(14, 166, W - 28, 260)];
	_body.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	_body.backgroundColor = [UIColor clearColor]; _body.font = GMFont(16); _body.textColor = GMInk();
	_body.delegate = self;
	[_scroll addSubview:_body];

	[self prefill];
	_scroll.contentSize = CGSizeMake(W, 460);
}

- (UITextField *)fieldIn:(UIView *)card y:(CGFloat)y placeholder:(NSString *)ph {
	UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(16, y, card.bounds.size.width - 32, 42)];
	f.autoresizingMask = UIViewAutoresizingFlexibleWidth; f.font = GMMedium(16); f.textColor = GMInk();
	f.placeholder = ph; f.delegate = self; f.autocorrectionType = UITextAutocorrectionTypeNo;
	[card addSubview:f];
	return f;
}
- (void)sepIn:(UIView *)card y:(CGFloat)y {
	UIView *s = [[UIView alloc] initWithFrame:CGRectMake(14, y, card.bounds.size.width - 28, 1)];
	s.autoresizingMask = UIViewAutoresizingFlexibleWidth; s.backgroundColor = GMHairline(); [card addSubview:s];
}

- (void)prefill {
	if (!_src) { [_to becomeFirstResponder]; return; }
	NSString *subj = _src.subject ?: @"";
	if (_forward) {
		_subject.text = [subj hasPrefix:@"Fwd:"] ? subj : [@"Fwd: " stringByAppendingString:subj];
	} else {
		_subject.text = [subj hasPrefix:@"Re:"] ? subj : [@"Re: " stringByAppendingString:subj];
		_to.text = _src.fromEmail ?: @"";
	}
	NSString *quoted = [NSString stringWithFormat:@"\n\n--- %@ %@ ---\n%@", _src.fromName ?: _src.fromEmail, GMT(@"wrote"), _src.body ?: @""];
	_body.text = quoted;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	self.navigationController.navigationBarHidden = YES;
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(kb:) name:UIKeyboardWillShowNotification object:nil];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(kb:) name:UIKeyboardWillHideNotification object:nil];
}
- (void)kb:(NSNotification *)n {
	BOOL show = [n.name isEqualToString:UIKeyboardWillShowNotification];
	CGRect e = [self.body convertRect:[[n.userInfo objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
	CGFloat h = show ? MAX(0, self.body.bounds.size.height - e.origin.y) : 0;
	_scroll.contentInset = UIEdgeInsetsMake(0, 0, h, 0);
	_scroll.scrollIndicatorInsets = _scroll.contentInset;
}

- (void)close { [self.view endEditing:YES]; [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)busy:(BOOL)b { if (b) { [_spin startAnimating]; } else [_spin stopAnimating]; }

- (void)send {
	[self.view endEditing:YES];
	NSString *to = [_to.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	if ([to rangeOfString:@"@"].location == NSNotFound) { [_to becomeFirstResponder]; return; }
	GMAccount *a = [GMAccount shared];
	NSArray *recips = [to componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@",; "]];
	NSMutableArray *clean = [NSMutableArray array];
	for (NSString *r in recips) { NSString *t = [r stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]; if (t.length) [clean addObject:t]; }
	NSData *raw = GMBuildMessage(a.email, a.displayName, to, nil, _subject.text, _body.text);
	[self busy:YES];
	__weak GMCompose *weakSelf = self;
	[GMSmtp sendRaw:raw recipients:clean completion:^(BOOL ok, NSString *err) {
		GMCompose *s = weakSelf; if (!s) return;
		[s busy:NO];
		if (ok) {
			[[GMImap shared] appendSent:raw done:nil];
			[s dismissViewControllerAnimated:YES completion:nil];
		} else {
			BOOL tls = [err rangeOfString:@"auth"].location != NSNotFound;
			GMAlert(GMT(@"error"), tls ? GMT(@"loginFailed") : GMT(@"sendFailed"));
		}
	}];
}

@end
