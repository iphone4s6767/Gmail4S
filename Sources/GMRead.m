#import "GMRead.h"
#import "GMStrings.h"
#import "GMImap.h"
#import "GMCompose.h"

@interface GMRead () <UIWebViewDelegate>
@end

@implementation GMRead {
	GMMessage *_m;
	GMMailbox *_box;
	UIScrollView *_scroll;
	GMGlassView *_bar;
	UIButton *_starBtn;
	UILabel *_bodyLabel;
	UIWebView *_web;
	CGFloat _webTop;
	UIActivityIndicatorView *_spin;
}

- (instancetype)initWithMessage:(GMMessage *)m box:(GMMailbox *)box {
	if ((self = [super initWithNibName:nil bundle:nil])) { _m = m; _box = box; }
	return self;
}

- (void)loadView {
	[super loadView];
	CGFloat W = self.body.bounds.size.width, top = GMTopInset();
	// top action bar
	_bar = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:24];
	_bar.frame = CGRectMake(10, top + 6, W - 20, 46); _bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	UIButton *back = [self barButton:@"←" sel:@selector(goBack)]; back.frame = CGRectMake(4, 3, 42, 40); [_bar addSubview:back];
	UIButton *del = [self barButton:@"🗑" sel:@selector(del)]; del.frame = CGRectMake(W - 20 - 180, 3, 42, 40); del.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin; [_bar addSubview:del];
	_starBtn = [self barButton:_m.starred ? @"★" : @"☆" sel:@selector(star)]; _starBtn.frame = CGRectMake(W - 20 - 134, 3, 42, 40); _starBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin; [_starBtn setTitleColor:_m.starred ? GMYellow() : GMInk() forState:UIControlStateNormal]; [_bar addSubview:_starBtn];
	UIButton *reply = [self barButton:@"↩" sel:@selector(reply)]; reply.frame = CGRectMake(W - 20 - 88, 3, 42, 40); reply.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin; [_bar addSubview:reply];
	UIButton *fwd = [self barButton:@"↪" sel:@selector(forward)]; fwd.frame = CGRectMake(W - 20 - 44, 3, 42, 40); fwd.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin; [_bar addSubview:fwd];
	[self.body addSubview:_bar];

	_scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, top + 58, W, self.body.bounds.size.height - top - 58)];
	_scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[self.body addSubview:_scroll];
	[self buildHeaderAndBody];
	_spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
	_spin.center = CGPointMake(W / 2, 160); [_scroll addSubview:_spin]; [_spin startAnimating];
}

- (UIButton *)barButton:(NSString *)g sel:(SEL)sel {
	UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
	[b setTitle:g forState:UIControlStateNormal]; [b setTitleColor:GMInk() forState:UIControlStateNormal];
	b.titleLabel.font = [UIFont systemFontOfSize:20];
	[b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
	return b;
}

- (void)buildHeaderAndBody {
	for (UIView *v in [_scroll.subviews copy]) if (v != _spin) [v removeFromSuperview];
	CGFloat W = _scroll.bounds.size.width, y = 10;
	UILabel *subj = [[UILabel alloc] initWithFrame:CGRectMake(16, y, W - 32, 0)];
	subj.numberOfLines = 0; subj.font = GMBold(20); subj.textColor = GMInk(); subj.backgroundColor = [UIColor clearColor];
	subj.text = _m.subject.length ? _m.subject : GMT(@"noSubject");
	CGSize ss = [subj sizeThatFits:CGSizeMake(W - 32, 400)]; subj.frame = CGRectMake(16, y, W - 32, ss.height);
	[_scroll addSubview:subj]; y += ss.height + 12;
	// sender card
	GMGlassView *card = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:16];
	card.frame = CGRectMake(10, y, W - 20, 60);
	UIImageView *av = [[UIImageView alloc] initWithImage:[GMStyle avatar:(_m.fromName.length ? _m.fromName : _m.fromEmail) diameter:40]];
	av.frame = CGRectMake(10, 10, 40, 40); [card addSubview:av];
	[GMStyle faviconForEmail:_m.fromEmail diameter:40 completion:^(UIImage *img) { if (img) av.image = img; }];
	UILabel *fn = [[UILabel alloc] initWithFrame:CGRectMake(60, 9, W - 20 - 150, 20)]; fn.font = GMMedium(15); fn.textColor = GMInk(); fn.backgroundColor = [UIColor clearColor]; fn.text = _m.fromName.length ? _m.fromName : _m.fromEmail; [card addSubview:fn];
	UILabel *fe = [[UILabel alloc] initWithFrame:CGRectMake(60, 30, W - 20 - 150, 18)]; fe.font = GMFont(12.5); fe.textColor = GMSub(); fe.backgroundColor = [UIColor clearColor]; fe.text = _m.fromEmail; [card addSubview:fe];
	UILabel *dt = [[UILabel alloc] initWithFrame:CGRectMake(W - 20 - 92, 9, 84, 20)]; dt.font = GMFont(12); dt.textColor = GMSub(); dt.textAlignment = NSTextAlignmentRight; dt.backgroundColor = [UIColor clearColor];
	static NSDateFormatter *df; static dispatch_once_t o; dispatch_once(&o, ^{ df = [[NSDateFormatter alloc] init]; df.dateFormat = @"d MMM HH:mm"; });
	dt.text = _m.date ? [df stringFromDate:_m.date] : @""; [card addSubview:dt];
	[_scroll addSubview:card]; y += 72;
	// body — render HTML in a web view when we have it, else plain text
	if (_m.bodyHTML.length) {
		_bodyLabel = nil;
		_webTop = y;
		_web = [[UIWebView alloc] initWithFrame:CGRectMake(0, y, W, 400)];
		_web.delegate = self;
		_web.opaque = NO;
		_web.backgroundColor = [UIColor whiteColor];
		_web.dataDetectorTypes = UIDataDetectorTypeLink | UIDataDetectorTypePhoneNumber;
		if ([_web respondsToSelector:@selector(scrollView)]) _web.scrollView.scrollEnabled = NO;
		NSString *wrapped = [NSString stringWithFormat:
			@"<!DOCTYPE html><html><head><meta charset=\"utf-8\">"
			 "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
			 "<style>html,body{margin:0;padding:12px;background:#fff;"
			 "font:15px -apple-system,Helvetica,Arial,sans-serif;color:#202124;"
			 "word-wrap:break-word;-webkit-text-size-adjust:100%%}"
			 "img{max-width:100%%;height:auto}table{max-width:100%%}"
			 "*{max-width:100%%;box-sizing:border-box}a{color:#1a73e8}</style></head>"
			 "<body>%@</body></html>", _m.bodyHTML];
		[_web loadHTMLString:wrapped baseURL:nil];
		[_scroll addSubview:_web];
		_scroll.contentSize = CGSizeMake(W, y + 400);
		return;
	}
	_bodyLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, y, W - 32, 0)];
	_bodyLabel.numberOfLines = 0; _bodyLabel.font = GMFont(15.5); _bodyLabel.textColor = GMHex(0x202124); _bodyLabel.backgroundColor = [UIColor clearColor];
	_bodyLabel.text = _m.body ?: @"";
	[self sizeBody:y];
}

- (void)webViewDidFinishLoad:(UIWebView *)wv {
	CGFloat W = _scroll.bounds.size.width;
	NSString *hs = [wv stringByEvaluatingJavaScriptFromString:@"Math.max(document.body.scrollHeight, document.documentElement.scrollHeight)"];
	CGFloat h = hs.floatValue; if (h < 40) h = 400;
	wv.frame = CGRectMake(0, _webTop, W, h);
	_scroll.contentSize = CGSizeMake(W, _webTop + h + 30);
	// re-measure once more after images settle
	__weak GMRead *weakSelf = self;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		GMRead *s = weakSelf; if (!s || s->_web != wv) return;
		NSString *h2s = [wv stringByEvaluatingJavaScriptFromString:@"Math.max(document.body.scrollHeight, document.documentElement.scrollHeight)"];
		CGFloat h2 = h2s.floatValue; if (h2 < 40) return;
		wv.frame = CGRectMake(0, s->_webTop, s->_scroll.bounds.size.width, h2);
		s->_scroll.contentSize = CGSizeMake(s->_scroll.bounds.size.width, s->_webTop + h2 + 30);
	});
}

// Open tapped links in the browser rather than inside the reader.
- (BOOL)webView:(UIWebView *)wv shouldStartLoadWithRequest:(NSURLRequest *)req navigationType:(UIWebViewNavigationType)nav {
	if (nav == UIWebViewNavigationTypeLinkClicked) { [[UIApplication sharedApplication] openURL:req.URL]; return NO; }
	return YES;
}

- (void)sizeBody:(CGFloat)y {
	CGFloat W = _scroll.bounds.size.width;
	CGSize bs = [_bodyLabel sizeThatFits:CGSizeMake(W - 32, 100000)];
	_bodyLabel.frame = CGRectMake(16, y, W - 32, bs.height);
	[_scroll addSubview:_bodyLabel];
	_scroll.contentSize = CGSizeMake(W, y + bs.height + 30);
}

- (void)viewDidLoad {
	[super viewDidLoad];
	if (_m.body.length || _m.bodyHTML.length) { [_spin stopAnimating]; return; }
	__weak GMRead *weakSelf = self;
	[[GMImap shared] openBody:_m box:_box completion:^(BOOL ok) {
		GMRead *s = weakSelf; if (!s) return;
		[s->_spin stopAnimating];
		if (!ok && !s->_m.body.length && !s->_m.bodyHTML.length) s->_m.body = GMT(@"error");
		[s buildHeaderAndBody];
	}];
}

- (void)goBack { [self.navigationController popViewControllerAnimated:YES]; }
- (void)star {
	_m.starred = !_m.starred;
	[_starBtn setTitle:_m.starred ? @"★" : @"☆" forState:UIControlStateNormal];
	[_starBtn setTitleColor:_m.starred ? GMYellow() : GMInk() forState:UIControlStateNormal];
	[[GMImap shared] setStarred:_m.starred message:_m box:_box done:nil];
}
- (void)del {
	__weak GMRead *weakSelf = self;
	[[GMImap shared] deleteMessage:_m box:_box done:^(BOOL ok) {
		if (ok) [weakSelf.navigationController popViewControllerAnimated:YES];
		else GMAlert(GMT(@"error"), nil);
	}];
}
- (void)reply { [GMNav() presentViewController:[[UINavigationController alloc] initWithRootViewController:[[GMCompose alloc] initReplyTo:_m forward:NO]] animated:YES completion:nil]; }
- (void)forward { [GMNav() presentViewController:[[UINavigationController alloc] initWithRootViewController:[[GMCompose alloc] initReplyTo:_m forward:YES]] animated:YES completion:nil]; }

@end
