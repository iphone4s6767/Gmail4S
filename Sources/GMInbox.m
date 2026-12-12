#import "GMInbox.h"
#import "GMStrings.h"
#import "GMImap.h"
#import "GMAccount.h"
#import "GMRead.h"
#import "GMCompose.h"
#import "GMDrawer.h"
#import "GMSettings.h"

static NSString *GMShortDate(NSDate *d) {
	if (!d) return @"";
	static NSDateFormatter *t, *md; static dispatch_once_t o;
	dispatch_once(&o, ^{ t = [[NSDateFormatter alloc] init]; t.dateFormat = @"HH:mm"; md = [[NSDateFormatter alloc] init]; md.dateFormat = @"d MMM"; });
	NSCalendar *c = [NSCalendar currentCalendar];
	unsigned u = NSYearCalendarUnit | NSMonthCalendarUnit | NSDayCalendarUnit;
	NSDateComponents *a = [c components:u fromDate:d], *b = [c components:u fromDate:[NSDate date]];
	return (a.year == b.year && a.month == b.month && a.day == b.day) ? [t stringFromDate:d] : [md stringFromDate:d];
}

#pragma mark - Row cell

@interface GMMailCell : UITableViewCell
@property (nonatomic, strong) GMMessage *msg;
@property (nonatomic, copy) void (^onStar)(void);
@end

@implementation GMMailCell {
	UIImageView *_avatar, *_card, *_dot;
	UILabel *_from, *_time, *_subject, *_snippet;
	UIButton *_star;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)r {
	if ((self = [super initWithStyle:style reuseIdentifier:r])) {
		self.backgroundColor = [UIColor clearColor];
		self.selectionStyle = UITableViewCellSelectionStyleNone;
		UIView *bg = [[UIView alloc] init]; bg.backgroundColor = [UIColor clearColor]; self.backgroundView = bg;
		_card = [[UIImageView alloc] init]; _card.userInteractionEnabled = YES;
		_card.image = [GMStyle glass:GMGlassClear radius:18 height:40 pressed:NO];
		[self.contentView addSubview:_card];
		_avatar = [[UIImageView alloc] init]; [_card addSubview:_avatar];
		_from = [[UILabel alloc] init]; _from.backgroundColor = [UIColor clearColor]; [_card addSubview:_from];
		_time = [[UILabel alloc] init]; _time.backgroundColor = [UIColor clearColor]; _time.textColor = GMSub(); _time.font = GMFont(12.5); _time.textAlignment = NSTextAlignmentRight; [_card addSubview:_time];
		_subject = [[UILabel alloc] init]; _subject.backgroundColor = [UIColor clearColor]; [_card addSubview:_subject];
		_snippet = [[UILabel alloc] init]; _snippet.backgroundColor = [UIColor clearColor]; _snippet.textColor = GMSub(); _snippet.font = GMFont(13.5); [_card addSubview:_snippet];
		_dot = [[UIImageView alloc] init]; [_card addSubview:_dot];
		_star = [UIButton buttonWithType:UIButtonTypeCustom]; _star.titleLabel.font = [UIFont systemFontOfSize:20];
		[_star addTarget:self action:@selector(starTap) forControlEvents:UIControlEventTouchUpInside];
		[_card addSubview:_star];
	}
	return self;
}
+ (CGFloat)height { return 86; }
- (void)starTap { if (_onStar) _onStar(); }
- (void)setMsg:(GMMessage *)m {
	_msg = m;
	_avatar.image = [GMStyle avatar:(m.fromName.length ? m.fromName : m.fromEmail) diameter:44];
	NSString *em = m.fromEmail;
	[GMStyle faviconForEmail:em diameter:44 completion:^(UIImage *img) {
		if (img && self->_msg == m && [self->_msg.fromEmail isEqualToString:em]) self->_avatar.image = img;
	}];
	_from.text = m.fromName.length ? m.fromName : (m.fromEmail ?: @"");
	_from.font = m.unread ? GMBold(15.5) : GMMedium(15.5);
	_from.textColor = GMInk();
	_time.text = GMShortDate(m.date);
	_subject.text = m.subject.length ? m.subject : GMT(@"noSubject");
	_subject.font = m.unread ? GMBold(14.5) : GMFont(14.5);
	_subject.textColor = m.unread ? GMInk() : GMHex(0x3C4043);
	_snippet.text = m.snippet ?: @"";
	_dot.image = m.unread ? [self dotImage] : nil;
	[_star setTitle:m.starred ? @"★" : @"☆" forState:UIControlStateNormal];
	[_star setTitleColor:m.starred ? GMYellow() : GMHex(0xB0B3B8) forState:UIControlStateNormal];
	[self setNeedsLayout];
}
- (UIImage *)dotImage {
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(10, 10), NO, 0);
	[GMBlue() setFill]; [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, 10, 10)] fill];
	UIImage *i = UIGraphicsGetImageFromCurrentImageContext(); UIGraphicsEndImageContext(); return i;
}
- (void)layoutSubviews {
	[super layoutSubviews];
	CGFloat W = self.contentView.bounds.size.width;
	_card.frame = CGRectMake(8, 4, W - 16, [GMMailCell height] - 10);
	CGFloat cw = _card.bounds.size.width;
	_avatar.frame = CGRectMake(12, 16, 44, 44);
	CGFloat x = 66, rx = cw - 12;
	_star.frame = CGRectMake(cw - 40, 22, 32, 32);
	_dot.frame = CGRectMake(cw - 54, 34, 10, 10);
	rx = cw - 60;
	_time.frame = CGRectMake(rx - 70, 12, 70, 16);
	_from.frame = CGRectMake(x, 11, rx - 70 - x - 4, 18);
	_subject.frame = CGRectMake(x, 31, rx - x, 18);
	_snippet.frame = CGRectMake(x, 49, cw - x - 16, 18);
}
@end

#pragma mark - Inbox

@implementation GMInbox {
	GMMailbox *_box;
	NSString *_title;
	UITableView *_table;
	UIRefreshControl *_refresh;
	NSMutableArray *_messages;
	NSInteger _total;
	BOOL _loading;
	GMGlassView *_topBar;
	UILabel *_empty;
	UIImageView *_emptyStar;
	GMDrawerView *_drawer;
	UIView *_dim;
	BOOL _searchMode;
	UITextField *_searchField;
}

- (instancetype)initWithBox:(GMMailbox *)box title:(NSString *)title {
	if ((self = [super initWithNibName:nil bundle:nil])) {
		_box = box; _title = [title copy]; _messages = [NSMutableArray array];
	}
	return self;
}

- (instancetype)initSearch {
	GMMailbox *b = [[GMMailbox alloc] init]; b.key = @"search";
	if ((self = [self initWithBox:b title:@""])) { _searchMode = YES; }
	return self;
}

- (void)loadView {
	[super loadView];
	CGFloat W = self.body.bounds.size.width;
	CGFloat top = GMTopInset();
	_table = [[UITableView alloc] initWithFrame:CGRectMake(0, top + 58, W, self.body.bounds.size.height - top - 58) style:UITableViewStylePlain];
	_table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	_table.backgroundColor = [UIColor clearColor]; _table.backgroundView = nil;
	_table.separatorStyle = UITableViewCellSeparatorStyleNone;
	_table.rowHeight = [GMMailCell height];
	_table.dataSource = self; _table.delegate = self;
	_table.contentInset = UIEdgeInsetsMake(6, 0, 80, 0);
	[self.body addSubview:_table];
	_refresh = [[UIRefreshControl alloc] init];
	[_refresh addTarget:self action:@selector(reload) forControlEvents:UIControlEventValueChanged];
	[_table addSubview:_refresh];

	// glass search bar
	_topBar = [[GMGlassView alloc] initWithGlass:GMGlassClear radius:24];
	_topBar.frame = CGRectMake(10, top + 6, W - 20, 46);
	_topBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
	UIButton *menu = [UIButton buttonWithType:UIButtonTypeCustom];
	[menu setTitle:_searchMode ? @"←" : @"☰" forState:UIControlStateNormal]; [menu setTitleColor:GMInk() forState:UIControlStateNormal];
	menu.titleLabel.font = [UIFont systemFontOfSize:22]; menu.frame = CGRectMake(4, 3, 40, 40);
	[menu addTarget:self action:_searchMode ? @selector(closeSearch) : @selector(openDrawer) forControlEvents:UIControlEventTouchUpInside];
	[_topBar addSubview:menu];
	if (_searchMode) {
		_searchField = [[UITextField alloc] initWithFrame:CGRectMake(48, 3, W - 20 - 56, 40)];
		_searchField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
		_searchField.font = GMFont(16); _searchField.textColor = GMInk();
		_searchField.placeholder = GMT(@"search");
		_searchField.returnKeyType = UIReturnKeySearch;
		_searchField.clearButtonMode = UITextFieldViewModeWhileEditing;
		_searchField.autocorrectionType = UITextAutocorrectionTypeNo;
		_searchField.autocapitalizationType = UITextAutocapitalizationTypeNone;
		_searchField.delegate = (id<UITextFieldDelegate>)self;
		[_topBar addSubview:_searchField];
	} else {
		UILabel *ph = [[UILabel alloc] initWithFrame:CGRectMake(48, 0, W - 160, 46)];
		ph.text = GMT(@"search"); ph.font = GMFont(16); ph.textColor = GMSub(); ph.backgroundColor = [UIColor clearColor];
		ph.autoresizingMask = UIViewAutoresizingFlexibleWidth; ph.tag = 55;
		[_topBar addSubview:ph];
		// make the whole search area tappable
		UIButton *searchBtn = [UIButton buttonWithType:UIButtonTypeCustom];
		searchBtn.frame = CGRectMake(44, 0, W - 20 - 140, 46);
		searchBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth;
		[searchBtn addTarget:self action:@selector(openSearch) forControlEvents:UIControlEventTouchUpInside];
		[_topBar addSubview:searchBtn];
		UIImageView *m = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"logo_4s"]];
		m.frame = CGRectMake(_topBar.bounds.size.width - 92, 10, 26, 26); m.contentMode = UIViewContentModeScaleAspectFit;
		m.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
		[_topBar addSubview:m];
		UIButton *av = [UIButton buttonWithType:UIButtonTypeCustom];
		[av setImage:[GMStyle avatar:[GMAccount shared].displayName diameter:34] forState:UIControlStateNormal];
		av.frame = CGRectMake(_topBar.bounds.size.width - 42, 6, 34, 34);
		av.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
		[av addTarget:self action:@selector(openSettings) forControlEvents:UIControlEventTouchUpInside];
		[_topBar addSubview:av];
	}
	[self.body addSubview:_topBar];

	// floating compose pill
	UIButton *compose = GMButton(nil, nil, GMGlassClear, 50, self, @selector(compose));
	[compose setTitle:[@"✎  " stringByAppendingString:GMT(@"compose")] forState:UIControlStateNormal];
	[compose setTitleColor:GMBlue() forState:UIControlStateNormal];
	compose.titleLabel.font = GMMedium(16);
	compose.frame = CGRectMake(W - 160, self.body.bounds.size.height - 70, 150, 50);
	compose.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin;
	[self.body addSubview:compose];

	_empty = [[UILabel alloc] initWithFrame:CGRectMake(20, 0, W - 40, 30)];
	_empty.autoresizingMask = UIViewAutoresizingFlexibleWidth; _empty.textAlignment = NSTextAlignmentCenter;
	_empty.font = GMMedium(17); _empty.textColor = GMSub(); _empty.backgroundColor = [UIColor clearColor]; _empty.hidden = YES;
	[self.body addSubview:_empty];
	_emptyStar = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"star_gold"]];
	_emptyStar.contentMode = UIViewContentModeScaleAspectFit; _emptyStar.hidden = YES;
	[self.body addSubview:_emptyStar];
}

- (void)viewDidLoad {
	[super viewDidLoad];
	if (_searchMode) { [self showEmpty:NO]; [_searchField becomeFirstResponder]; return; }
	[self loadCache]; [self reload];
}

- (void)openSearch { GMPush([[GMInbox alloc] initSearch]); }
- (void)closeSearch { [_searchField resignFirstResponder]; [self.navigationController popViewControllerAnimated:YES]; }

- (BOOL)textFieldShouldReturn:(UITextField *)tf {
	NSString *q = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
	[tf resignFirstResponder];
	if (!q.length) return YES;
	_box.searchQuery = q;
	[_messages removeAllObjects]; _total = 0; [_table reloadData];
	_empty.text = GMT(@"searching"); [self showEmpty:YES];
	[self reload];
	return YES;
}

- (void)reloadTexts {
	UILabel *ph = (UILabel *)[_topBar viewWithTag:55]; ph.text = GMT(@"search");
	[_table reloadData];
}

- (void)layoutEmpty {
	CGFloat W = self.body.bounds.size.width, H = self.body.bounds.size.height;
	_emptyStar.frame = CGRectMake((W - 150) / 2, H / 2 - 130, 150, 150);
	_empty.frame = CGRectMake(20, H / 2 + 30, W - 40, 30);
}

- (void)showEmpty:(BOOL)show {
	[self layoutEmpty];
	BOOL starred = [_box.key isEqualToString:@"starred"];
	_emptyStar.hidden = !(show && starred);
	_empty.hidden = !show;
	_empty.text = starred ? GMT(@"nothingStarred") : GMT(@"empty");
}

- (void)reload { [self loadFrom:0]; }

// --- instant lists: memory + disk cache per mailbox ---
static NSMutableDictionary *gListCache;
+ (void)initialize { if (self == [GMInbox class]) gListCache = [NSMutableDictionary dictionary]; }

static NSString *CachePathForKey(NSString *key) {
	NSString *dir = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
	return [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"gm-list-%@.dat", key ?: @"inbox"]];
}

- (void)loadCache {
	if (_searchMode) return;
	NSString *key = _box.key ?: @"inbox";
	NSArray *mem = [gListCache objectForKey:key];
	if (!mem) {
		NSData *d = [NSData dataWithContentsOfFile:CachePathForKey(key)];
		if (d) mem = [NSKeyedUnarchiver unarchiveObjectWithData:d];
		if ([mem isKindOfClass:[NSArray class]]) [gListCache setObject:mem forKey:key];
	}
	if ([mem isKindOfClass:[NSArray class]] && mem.count) {
		[_messages setArray:mem];
		[_table reloadData];
		[self showEmpty:NO];
	}
}

- (void)saveCache {
	if (_searchMode || _messages.count == 0) return;
	NSString *key = _box.key ?: @"inbox";
	NSArray *top = _messages.count > 60 ? [_messages subarrayWithRange:NSMakeRange(0, 60)] : [_messages copy];
	[gListCache setObject:top forKey:key];
	dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_BACKGROUND, 0), ^{
		[NSKeyedArchiver archiveRootObject:top toFile:CachePathForKey(key)];
	});
}

- (void)loadFrom:(NSInteger)offset {
	if (_loading) return;
	_loading = YES;
	if (_messages.count == 0 && offset == 0) [self showEmpty:NO];
	__weak GMInbox *weakSelf = self;
	[[GMImap shared] messagesInBox:_box offset:offset limit:25 completion:^(NSArray *msgs, NSInteger total, NSString *err) {
		GMInbox *s = weakSelf; if (!s) return;
		s->_loading = NO;
		[s->_refresh endRefreshing];
		if (err) {
			if (s->_messages.count == 0) { [s showEmpty:YES]; s->_empty.text = err; }
			return;
		}
		if (offset == 0) [s->_messages removeAllObjects];
		[s->_messages addObjectsFromArray:msgs];
		s->_total = total;
		[s->_table reloadData];
		if (s->_searchMode && s->_messages.count == 0) s->_empty.text = GMT(@"noResults");
		[s showEmpty:(s->_messages.count == 0)];
		if (offset == 0) [s saveCache];
	}];
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _messages.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
	GMMailCell *c = (GMMailCell *)[t dequeueReusableCellWithIdentifier:@"m"];
	if (!c) c = [[GMMailCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"m"];
	GMMessage *m = [_messages objectAtIndex:ip.row];
	c.msg = m;
	__weak GMInbox *weakSelf = self;
	c.onStar = ^{
		GMInbox *s = weakSelf; if (!s) return;
		m.starred = !m.starred;
		[s->_table reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];
		[[GMImap shared] setStarred:m.starred message:m box:s->_box done:nil];
	};
	if (ip.row >= (NSInteger)_messages.count - 4 && (NSInteger)_messages.count < _total) [self loadFrom:_messages.count];
	return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
	GMMessage *m = [_messages objectAtIndex:ip.row];
	GMPush([[GMRead alloc] initWithMessage:m box:_box]);
	if (m.unread) { m.unread = NO; [t reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone]; }
}

- (void)compose { [GMNav() presentViewController:[[UINavigationController alloc] initWithRootViewController:[[GMCompose alloc] init]] animated:YES completion:nil]; }
- (void)openSettings { GMPush([[GMSettings alloc] init]); }

- (void)openDrawer {
	if (_drawer) return;
	_dim = [[UIView alloc] initWithFrame:self.view.bounds];
	_dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.0];
	_dim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	[_dim addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(closeDrawer)]];
	[self.view addSubview:_dim];
	CGFloat w = MIN(300, self.view.bounds.size.width - 48);
	_drawer = [[GMDrawerView alloc] initWithFrame:CGRectMake(-w, 0, w, self.view.bounds.size.height) currentKey:_box.key];
	__weak GMInbox *weakSelf = self;
	_drawer.onSelect = ^(GMMailbox *box, NSString *title) {
		[weakSelf closeDrawer];
		[weakSelf switchToBox:box title:title];
	};
	_drawer.onSettings = ^{ [weakSelf closeDrawer]; [weakSelf openSettings]; };
	[self.view addSubview:_drawer];
	[UIView animateWithDuration:0.25 animations:^{ _dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.3]; _drawer.frame = CGRectMake(0, 0, w, self.view.bounds.size.height); }];
}
- (void)closeDrawer {
	UIView *d = _drawer, *dim = _dim; _drawer = nil; _dim = nil;
	[UIView animateWithDuration:0.22 animations:^{ dim.backgroundColor = [UIColor clearColor]; d.frame = CGRectOffset(d.frame, -d.frame.size.width, 0); } completion:^(BOOL f) { [d removeFromSuperview]; [dim removeFromSuperview]; }];
}
- (void)switchToBox:(GMMailbox *)box title:(NSString *)title {
	_box = box; _title = title;
	[_messages removeAllObjects]; _total = 0; [_table reloadData];
	[_table setContentOffset:CGPointZero animated:NO];
	[self loadCache];
	[self reload];
}

@end
