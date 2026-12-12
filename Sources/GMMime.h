#import <Foundation/Foundation.h>

// Encoded-word decoding (=?utf-8?B?..?=), transfer decodings, charset mapping,
// and pulling readable text out of a raw RFC822 message.
NSString *GMDecodeWord(NSString *s);                         // MIME encoded words in a header
NSStringEncoding GMEncodingForCharset(NSString *charset);
NSData *GMDecodeBase64(NSString *s);
NSData *GMDecodeQuotedPrintable(NSString *s);
NSString *GMStripHTML(NSString *html);
// From a full message source: best plain text (and the HTML, if any, via *html).
NSString *GMBestText(NSData *raw, NSString **htmlOut);
