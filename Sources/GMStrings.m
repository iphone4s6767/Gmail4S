#import "GMStrings.h"

NSString *const GMLanguageDidChangeNotification = @"GMLanguageDidChange";

static NSDictionary *Table(NSString *lang) {
	static NSDictionary *en, *ru;
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		en = @{
			@"signIn": @"Sign in",
			@"signInSub": @"Use your Google Account to access Gmail",
			@"emailOrPhone": @"Email or phone",
			@"forgotEmail": @"Forgot email?",
			@"createAccount": @"Create account",
			@"next": @"Next",
			@"back": @"Back",
			@"appPassword": @"App password",
			@"appPasswordHint": @"Gmail needs a 16-letter app password, not your normal password. Create it on a newer phone: Google Account - Security - App passwords (myaccount.google.com/apppasswords). This old Safari cannot open that page. Enter the 16 letters here.",
			@"getAppPassword": @"Get app password",
			@"passwordField": @"App password (16 letters)",
			@"signingIn": @"Signing in…",
			@"loginFailed": @"Sign-in failed. Check the email and the app password.",
			@"tlsFailed": @"Secure connection failed. On iOS 6–9 a TLS-fix tweak and the ISRG Root X1 certificate are needed.",
			@"gmailAppPwRu": @"",
			@"search": @"Search in mail",
			@"searching": @"Searching…",
			@"noResults": @"Nothing found",
			@"allInboxes": @"All inboxes",
			@"primary": @"Primary",
			@"social": @"Social",
			@"promotions": @"Promotions",
			@"updates": @"Updates",
			@"starred": @"Starred",
			@"snoozed": @"Snoozed",
			@"important": @"Important",
			@"purchases": @"Purchases",
			@"sent": @"Sent",
			@"scheduled": @"Scheduled",
			@"outbox": @"Outbox",
			@"drafts": @"Drafts",
			@"spam": @"Spam",
			@"trash": @"Trash",
			@"allMail": @"All mail",
			@"compose": @"Compose",
			@"nothingStarred": @"Nothing in Starred",
			@"empty": @"Nothing here",
			@"loading": @"Loading…",
			@"to": @"To",
			@"from": @"From",
			@"subject": @"Subject",
			@"composeEmail": @"Compose email",
			@"send": @"Send",
			@"sending": @"Sending…",
			@"sent2": @"Sent",
			@"sendFailed": @"Couldn't send the message.",
			@"noSubject": @"(no subject)",
			@"reply": @"Reply",
			@"replyAll": @"Reply all",
			@"forward": @"Forward",
			@"delete": @"Delete",
			@"archive": @"Archive",
			@"markRead": @"Mark read",
			@"markUnread": @"Mark unread",
			@"star": @"Star",
			@"unstar": @"Unstar",
			@"deleted": @"Deleted",
			@"archived": @"Archived",
			@"refresh": @"Refresh",
			@"settings": @"Settings",
			@"account": @"Account",
			@"signOut": @"Sign out",
			@"signOutConfirm": @"Sign out of this account?",
			@"language": @"Language",
			@"about": @"About",
			@"aboutText": @"Gmail client in the liquid-glass style for old iPhones (iOS 6–10). Logs in with a Gmail app password over IMAP/SMTP. Unofficial, not made by Google.",
			@"cancel": @"Cancel",
			@"ok": @"OK",
			@"error": @"Error",
			@"wrote": @"wrote:",
			@"today": @"Today",
			@"yesterday": @"Yesterday",
		};
		ru = @{
			@"signIn": @"Вход",
			@"signInSub": @"Войдите в аккаунт Google для доступа к Gmail",
			@"emailOrPhone": @"Телефон или адрес эл. почты",
			@"forgotEmail": @"Забыли адрес эл. почты?",
			@"createAccount": @"Создать аккаунт",
			@"next": @"Далее",
			@"back": @"Назад",
			@"appPassword": @"Пароль приложения",
			@"appPasswordHint": @"Нужен пароль приложения Gmail (16 букв), а не обычный пароль. Создайте его на современном телефоне: аккаунт Google → Безопасность → Пароли приложений (myaccount.google.com/apppasswords). Здесь, в старом Safari, эта страница не откроется. Введите 16 букв сюда.",
			@"getAppPassword": @"Получить пароль приложения",
			@"passwordField": @"Пароль приложения (16 букв)",
			@"signingIn": @"Выполняется вход…",
			@"loginFailed": @"Не удалось войти. Проверьте почту и пароль приложения.",
			@"tlsFailed": @"Защищённое соединение не удалось. На iOS 6–9 нужен TLS-твик и сертификат ISRG Root X1.",
			@"gmailAppPwRu": @"",
			@"search": @"Поиск в почте",
			@"searching": @"Поиск…",
			@"noResults": @"Ничего не найдено",
			@"allInboxes": @"Все ящики",
			@"primary": @"Несортированные",
			@"social": @"Соцсети",
			@"promotions": @"Промоакции",
			@"updates": @"Оповещения",
			@"starred": @"Помеченные",
			@"snoozed": @"Отложенные",
			@"important": @"Важное",
			@"purchases": @"Покупки",
			@"sent": @"Отправленные",
			@"scheduled": @"Запланированные",
			@"outbox": @"Исходящие",
			@"drafts": @"Черновики",
			@"spam": @"Спам",
			@"trash": @"Корзина",
			@"allMail": @"Вся почта",
			@"compose": @"Написать",
			@"nothingStarred": @"Нет помеченных писем",
			@"empty": @"Здесь пусто",
			@"loading": @"Загрузка…",
			@"to": @"Кому",
			@"from": @"От",
			@"subject": @"Тема",
			@"composeEmail": @"Текст письма",
			@"send": @"Отправить",
			@"sending": @"Отправка…",
			@"sent2": @"Отправлено",
			@"sendFailed": @"Не удалось отправить письмо.",
			@"noSubject": @"(без темы)",
			@"reply": @"Ответить",
			@"replyAll": @"Ответить всем",
			@"forward": @"Переслать",
			@"delete": @"Удалить",
			@"archive": @"В архив",
			@"markRead": @"Прочитано",
			@"markUnread": @"Не прочитано",
			@"star": @"Пометить",
			@"unstar": @"Снять метку",
			@"deleted": @"Удалено",
			@"archived": @"В архиве",
			@"refresh": @"Обновить",
			@"settings": @"Настройки",
			@"account": @"Аккаунт",
			@"signOut": @"Выйти",
			@"signOutConfirm": @"Выйти из этого аккаунта?",
			@"language": @"Язык",
			@"about": @"О приложении",
			@"aboutText": @"Клиент Gmail в стеклянном стиле для старых iPhone (iOS 6–10). Вход по паролю приложения Gmail через IMAP/SMTP. Неофициальный, сделан не Google.",
			@"cancel": @"Отмена",
			@"ok": @"OK",
			@"error": @"Ошибка",
			@"wrote": @"писал(а):",
			@"today": @"Сегодня",
			@"yesterday": @"Вчера",
		};
	});
	return [lang isEqualToString:@"ru"] ? ru : en;
}

NSString *GMTen(NSString *key) { return [Table(@"en") objectForKey:key] ?: key; }
NSString *GMTru(NSString *key) { return [Table(@"ru") objectForKey:key] ?: key; }
NSString *GMT(NSString *key) { return [Table([GMLang current]) objectForKey:key] ?: GMTen(key); }

@implementation GMLang
+ (NSString *)current {
	NSString *v = [[NSUserDefaults standardUserDefaults] stringForKey:@"gm.lang"];
	if (v) return v;
	NSString *sys = [[[NSLocale preferredLanguages] objectAtIndex:0] substringToIndex:2];
	return [sys isEqualToString:@"ru"] ? @"ru" : @"en";
}
+ (void)setCurrent:(NSString *)code {
	[[NSUserDefaults standardUserDefaults] setObject:code forKey:@"gm.lang"];
	[[NSNotificationCenter defaultCenter] postNotificationName:GMLanguageDidChangeNotification object:nil];
}
+ (NSString *)displayName {
	return [[self current] isEqualToString:@"ru"] ? @"Русский" : @"English (US)";
}
@end
