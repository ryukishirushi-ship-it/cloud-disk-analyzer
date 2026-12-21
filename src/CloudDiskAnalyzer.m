// Cloud Disk Analyzer
// Displays cloud logical size and local physical disk usage for the selected items
// (or current folder) in macOS Finder, without downloading dataless cloud-only files.
// Process-wide dataless materialization is disabled via setiopolicy_np().
#import <AppKit/AppKit.h>
#include <errno.h>
#include <fts.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sqlite3.h>

// ── Google Drive の保存容量（契約上限と使用量）──
// Google Drive for desktop が手元の DB（properties.driveway_account）に持っている protobuf を読む。通信はしない。
static BOOL pbVarint(const uint8_t *b, size_t n, size_t *i, uint64_t *v) {
    uint64_t r = 0; int sh = 0;
    while (*i < n && sh < 64) { uint8_t c = b[(*i)++]; r |= (uint64_t)(c & 0x7f) << sh; sh += 7; if (c < 0x80) { *v = r; return YES; } }
    return NO;
}
// 指定フィールドの length-delimited を探す
static NSData *pbField(NSData *d, uint64_t field) {
    const uint8_t *b = d.bytes; size_t n = d.length, i = 0;
    while (i < n) {
        uint64_t k, v; if (!pbVarint(b, n, &i, &k)) return nil;
        uint64_t f = k >> 3, t = k & 7;
        if (t == 0) { if (!pbVarint(b, n, &i, &v)) return nil; }
        else if (t == 2) { if (!pbVarint(b, n, &i, &v) || i + v > n) return nil; if (f == field) return [d subdataWithRange:NSMakeRange(i, v)]; i += v; }
        else if (t == 1) i += 8; else if (t == 5) i += 4; else return nil;
    }
    return nil;
}
static BOOL pbInt(NSData *d, uint64_t field, uint64_t *out) {
    const uint8_t *b = d.bytes; size_t n = d.length, i = 0;
    while (i < n) {
        uint64_t k, v; if (!pbVarint(b, n, &i, &k)) return NO;
        uint64_t f = k >> 3, t = k & 7;
        if (t == 0) { if (!pbVarint(b, n, &i, &v)) return NO; if (f == field) { *out = v; return YES; } }
        else if (t == 2) { if (!pbVarint(b, n, &i, &v)) return NO; i += v; }
        else if (t == 1) i += 8; else if (t == 5) i += 4; else return NO;
    }
    return NO;
}

// email に対応する {limit, used}。取れなければ NO
static BOOL googleQuota(NSString *email, uint64_t *limit, uint64_t *used) {
    NSString *base = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/Google/DriveFS"];
    for (NSString *dir in [NSFileManager.defaultManager contentsOfDirectoryAtPath:base error:nil]) {
        NSString *db = [[base stringByAppendingPathComponent:dir] stringByAppendingPathComponent:@"metadata_sqlite_db"];
        if (![NSFileManager.defaultManager fileExistsAtPath:db]) continue;
        sqlite3 *h = NULL;
        NSString *uri = [@"file:" stringByAppendingString:[db stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLPathAllowedCharacterSet]];
        if (sqlite3_open_v2(uri.UTF8String, &h, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, NULL) != SQLITE_OK) { sqlite3_close(h); continue; }
        sqlite3_busy_timeout(h, 500);
        sqlite3_stmt *st = NULL; NSData *blob = nil;
        if (sqlite3_prepare_v2(h, "select value from properties where property='driveway_account'", -1, &st, NULL) == SQLITE_OK &&
            sqlite3_step(st) == SQLITE_ROW)
            blob = [NSData dataWithBytes:sqlite3_column_blob(st, 0) length:sqlite3_column_bytes(st, 0)];
        sqlite3_finalize(st); sqlite3_close(h);
        if (!blob) continue;
        NSData *acct = pbField(blob, 2);
        NSData *who = acct ? pbField(acct, 1) : nil;
        NSData *mail = who ? pbField(who, 8) : nil;
        NSString *m = mail ? [[NSString alloc] initWithData:mail encoding:NSUTF8StringEncoding] : nil;
        if (email.length && m && ![m isEqualToString:email]) continue;
        NSData *q = pbField(pbField(acct, 3) ?: [NSData data], 1);
        if (q && pbInt(q, 1, limit) && pbInt(q, 3, used)) return YES;
    }
    return NO;
}


// Dropbox の契約容量（~/.dropbox/info.json の subscription_type から。1 TB = 1024^4 で Dropbox の表示に合わせる）
static uint64_t dropboxPlanBytes(NSString **planName) {
    NSData *d = [NSData dataWithContentsOfFile:[NSHomeDirectory() stringByAppendingPathComponent:@".dropbox/info.json"]];
    if (!d) return 0;
    NSDictionary *j = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
    NSDictionary *acct = [j[@"personal"] isKindOfClass:NSDictionary.class] ? j[@"personal"] : nil;
    if (!acct) return 0;
    NSString *t = [acct[@"subscription_type"] description].lowercaseString;
    const uint64_t TB = 1ULL << 40;
    if (planName) *planName = acct[@"subscription_type"];
    if ([t isEqualToString:@"basic"]) return 2ULL << 30;
    if ([t isEqualToString:@"plus"]) return 2 * TB;
    if ([t isEqualToString:@"pro"] || [t containsString:@"professional"] || [t containsString:@"essentials"]) return 3 * TB;
    return 0;
}

static NSString *fmtBin(uint64_t b) { // Google の画面と同じ単位（1 TB = 1024^4）
    NSByteCountFormatter *f = [NSByteCountFormatter new];
    f.countStyle = NSByteCountFormatterCountStyleBinary;
    return [f stringFromByteCount:(long long)b];
}

typedef struct {
    int64_t cloud;      // 公称サイズ合計（クラウド上の容量）
    int64_t local;      // ディスク上の実使用量（この Mac に入っている分）
    NSUInteger files;
    NSUInteger cloudOnly;
    NSUInteger unknown;
} Usage;

static NSArray<NSString *> *kGoogleExts;

static Usage measurePath(NSString *path) {
    Usage u = {0};
    char *paths[] = {(char *)path.fileSystemRepresentation, NULL};
    FTS *tree = fts_open(paths, FTS_PHYSICAL | FTS_NOCHDIR, NULL);
    if (!tree) { u.unknown++; return u; }
    for (;;) {
        errno = 0;
        FTSENT *e = fts_read(tree);
        if (!e) { if (errno) u.unknown++; break; }
        switch (e->fts_info) {
            case FTS_D: {
                // Apple TN3150: Do not descend into dataless (undownloaded) directories
                if (e->fts_statp && (e->fts_statp->st_flags & SF_DATALESS) != 0) {
                    u.cloudOnly++;
                    u.unknown++;
                    fts_set(tree, e, FTS_SKIP);
                }
                break;
            }
            case FTS_F: {
                const struct stat *st = e->fts_statp;
                BOOL dataless = (st->st_flags & SF_DATALESS) != 0;
                NSString *name = [[NSString alloc] initWithBytes:e->fts_name length:e->fts_namelen encoding:NSUTF8StringEncoding];
                BOOL gdoc = [kGoogleExts containsObject:name.pathExtension.lowercaseString];
                if (dataless) u.cloudOnly++;
                if (gdoc || (dataless && st->st_size == 0)) { u.unknown++; break; }
                u.cloud += st->st_size;
                u.local += (int64_t)st->st_blocks * 512;
                u.files++;
                break;
            }
            case FTS_DNR: case FTS_ERR: case FTS_NS:
                if (e->fts_errno == EDEADLK) u.cloudOnly++;
                u.unknown++;
                break;
            default:
                break;
        }
    }
    fts_close(tree);
    return u;
}

static BOOL isJapanese(void) {
    static int cached = -1;
    if (cached < 0) {
        NSString *lang = NSLocale.preferredLanguages.firstObject ?: @"en";
        cached = [lang hasPrefix:@"ja"] ? 1 : 0;
    }
    return cached == 1;
}

static NSString *L(NSString *ja, NSString *en) {
    return isJapanese() ? ja : en;
}

static NSString *fmt(int64_t b) {
    static NSByteCountFormatter *f;
    if (!f) { f = [NSByteCountFormatter new]; f.countStyle = NSByteCountFormatterCountStyleDecimal; }
    if (b <= 0) return @"0 B";
    return [f stringFromByteCount:b];
}

static NSString *num(NSUInteger n) {
    static NSNumberFormatter *f;
    if (!f) { f = [NSNumberFormatter new]; f.numberStyle = NSNumberFormatterDecimalStyle; }
    return [f stringFromNumber:@(n)];
}

static NSString *home(void) { return NSHomeDirectory(); }

// クラウドの置き場の根っこ（Dropbox / Google Drive / iCloud Drive）とその表示名
static NSString *cloudRoot(NSString *path, NSString **label) {
    NSString *cs = [home() stringByAppendingString:@"/Library/CloudStorage/"];
    if ([path hasPrefix:cs]) {
        NSString *rest = [path substringFromIndex:cs.length];
        NSString *top = [rest pathComponents].firstObject;
        if (!top.length) return nil;
        NSString *name = top;
        if ([top hasPrefix:@"GoogleDrive"]) name = @"Google Drive";
        else if ([top hasPrefix:@"Dropbox"]) name = @"Dropbox";
        else if ([top hasPrefix:@"OneDrive"]) name = @"OneDrive";
        if (label) *label = name;
        return [cs stringByAppendingPathComponent:top];
    }
    NSString *md = [home() stringByAppendingString:@"/Library/Mobile Documents/"];
    if ([path hasPrefix:md]) { if (label) *label = @"iCloud Drive"; return nil; } // iCloud 全体は重いので計らない
    return nil;
}

static BOOL isCloudPath(NSString *path) {
    return [path hasPrefix:[home() stringByAppendingString:@"/Library/CloudStorage/"]] ||
           [path hasPrefix:[home() stringByAppendingString:@"/Library/Mobile Documents/"]];
}

@interface Meter : NSObject <NSApplicationDelegate>
@property NSStatusItem *item;
@property NSPanel *strip;
@property NSTextField *label, *label2;
@property BOOL selIsRoot;
@property NSString *quotaText;
@property NSDate *quotaAt;
@property NSString *quotaRoot;
@property NSAppleScript *script;
@property NSString *lastKey;
@property NSUInteger generation;
@property NSString *selText, *rootText, *shortText;
@property NSMutableDictionary<NSString *, NSValue *> *rootCache;
@property NSMutableDictionary<NSString *, NSDate *> *rootTime;
@property NSMutableSet<NSString *> *rootBusy;
@property dispatch_queue_t selQueue, rootQueue;
@property BOOL stripOn;
@property NSMenuItem *selItem, *rootItem, *diskItem, *toggleItem;
@end

@implementation Meter

- (void)applicationDidFinishLaunching:(NSNotification *)n {
    self.selQueue = dispatch_queue_create("sel", DISPATCH_QUEUE_SERIAL);
    self.rootQueue = dispatch_queue_create("root", DISPATCH_QUEUE_SERIAL);
    self.rootCache = [NSMutableDictionary new];
    self.rootTime = [NSMutableDictionary new];
    self.rootBusy = [NSMutableSet new];
    self.stripOn = ![[NSUserDefaults standardUserDefaults] boolForKey:@"stripOff"];
    self.selText = @""; self.rootText = @"";

    self.script = [[NSAppleScript alloc] initWithSource:
        @"tell application \"Finder\"\n"
         "set out to \"\"\n"
         "try\n"
         "set b to bounds of front Finder window\n"
         "set out to (item 1 of b as text) & \",\" & (item 2 of b as text) & \",\" & (item 3 of b as text) & \",\" & (item 4 of b as text)\n"
         "end try\n"
         "set out to out & linefeed\n"
         "try\n"
         "set out to out & POSIX path of (target of front Finder window as alias)\n"
         "end try\n"
         "set out to out & linefeed\n"
         "try\n"
         "set sel to selection\n"
         "set n to count of sel\n"
         "if n > 300 then set n to 300\n"
         "repeat with i from 1 to n\n"
         "try\n"
         "set out to out & POSIX path of ((item i of sel) as alias) & linefeed\n"
         "end try\n"
         "end repeat\n"
         "end try\n"
         "return out\n"
         "end tell"];

    // Menu bar icon is hidden by default (enable with: defaults write org.clouddiskanalyzer.app showMenuBar -bool YES)
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"showMenuBar"]) {
        self.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
        self.item.button.title = @"☁︎";
    }
    NSMenu *menu = [NSMenu new];
    self.selItem = [menu addItemWithTitle:L(@"Finder で選ぶと表示します", @"Select items in Finder") action:nil keyEquivalent:@""];
    self.rootItem = [menu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    self.diskItem = [menu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    [menu addItem:NSMenuItem.separatorItem];
    self.toggleItem = [menu addItemWithTitle:L(@"Finder の下に帯を表示", @"Show bar below Finder") action:@selector(toggleStrip) keyEquivalent:@""];
    self.toggleItem.target = self;
    self.toggleItem.state = self.stripOn ? NSControlStateValueOn : NSControlStateValueOff;
    NSMenuItem *q = [menu addItemWithTitle:L(@"終了", @"Quit") action:@selector(terminate:) keyEquivalent:@"q"];
    q.target = NSApp;
    self.item.menu = menu;

    self.strip = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 600, 30)
        styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    self.strip.level = NSFloatingWindowLevel;
    self.strip.opaque = NO;
    self.strip.backgroundColor = NSColor.clearColor;
    self.strip.hasShadow = YES;
    self.strip.ignoresMouseEvents = YES;
    self.strip.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorTransient;
    NSVisualEffectView *fx = [[NSVisualEffectView alloc] initWithFrame:self.strip.contentView.bounds];
    fx.material = NSVisualEffectMaterialHUDWindow;
    fx.state = NSVisualEffectStateActive;
    fx.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    fx.wantsLayer = YES;
    fx.layer.cornerRadius = 7;
    fx.layer.masksToBounds = YES;
    fx.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    self.strip.contentView = fx;
    self.label = [NSTextField labelWithString:@""];
    self.label.font = [NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightSemibold];
    self.label.textColor = NSColor.labelColor;
    self.label.lineBreakMode = NSLineBreakByTruncatingHead;
    self.label.frame = NSMakeRect(12, 6, 330, 18);
    self.label.autoresizingMask = NSViewWidthSizable;
    [fx addSubview:self.label];
    self.label2 = [NSTextField labelWithString:@""];
    self.label2.font = [NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightRegular];
    self.label2.alignment = NSTextAlignmentRight;
    self.label2.textColor = NSColor.secondaryLabelColor;
    self.label2.lineBreakMode = NSLineBreakByTruncatingMiddle;
    self.label2.frame = NSMakeRect(346, 7, 242, 16);
    self.label2.autoresizingMask = NSViewMinXMargin;
    [fx addSubview:self.label2];

    [NSTimer scheduledTimerWithTimeInterval:0.5 target:self selector:@selector(tick) userInfo:nil repeats:YES];
}

// 起動中にもう一度アプリを開くと終了する（メニューバーを出さないので、これが終了方法）
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)v {
    [NSApp terminate:nil];
    return NO;
}

- (void)toggleStrip {
    self.stripOn = !self.stripOn;
    [[NSUserDefaults standardUserDefaults] setBool:!self.stripOn forKey:@"stripOff"];
    self.toggleItem.state = self.stripOn ? NSControlStateValueOn : NSControlStateValueOff;
    if (!self.stripOn) [self.strip orderOut:nil];
}

- (NSString *)diskFree {
    NSURL *u = [NSURL fileURLWithPath:home()];
    NSNumber *v = nil;
    [u getResourceValue:&v forKey:NSURLVolumeAvailableCapacityForImportantUsageKey error:nil];
    return v ? fmt(v.longLongValue) : @"?";
}

- (void)tick {
    NSRunningApplication *front = NSWorkspace.sharedWorkspace.frontmostApplication;
    if (![front.bundleIdentifier isEqualToString:@"com.apple.finder"]) { [self.strip orderOut:nil]; return; }

    NSDictionary *err = nil;
    NSString *out = [self.script executeAndReturnError:&err].stringValue;
    if (!out) { [self.strip orderOut:nil]; return; }
    NSArray<NSString *> *lines = [out componentsSeparatedByString:@"\n"];
    NSString *bounds = lines.count > 0 ? lines[0] : @"";
    NSString *target = lines.count > 1 ? lines[1] : @"";
    NSMutableArray<NSString *> *sel = [NSMutableArray new];
    for (NSUInteger i = 2; i < lines.count; i++) if (lines[i].length) [sel addObject:lines[i]];

    BOOL usingFolder = sel.count == 0;
    NSArray<NSString *> *paths = usingFolder ? (target.length ? @[target] : @[]) : sel;
    NSMutableArray *clean = [NSMutableArray new];
    for (NSString *p in paths) {
        NSString *s = p;
        if (s.length > 1 && [s hasSuffix:@"/"]) s = [s substringToIndex:s.length - 1];
        [clean addObject:s.stringByResolvingSymlinksInPath];
    }
    NSString *key = [[clean componentsJoinedByString:@"|"] stringByAppendingFormat:@"#%d", usingFolder];
    if (![key isEqualToString:self.lastKey]) {
        self.lastKey = key;
        [self startMeasure:clean folder:usingFolder];
    }
    [self refreshRootFor:clean.firstObject];
    [self placeStrip:bounds];
}

- (void)startMeasure:(NSArray<NSString *> *)paths folder:(BOOL)folder {
    NSUInteger gen = ++self.generation;
    if (!paths.count) { self.selText = @""; self.shortText = @"☁︎"; [self render]; return; }
    NSString *rootLabel = nil; NSString *r0 = cloudRoot(paths[0], &rootLabel);
    NSString *what = (paths.count == 1 && r0 && [paths[0] isEqualToString:r0]) ? rootLabel
                   : paths.count == 1 ? paths[0].lastPathComponent
                                      : [NSString stringWithFormat:L(@"%lu 項目", @"%lu items"), (unsigned long)paths.count];
    self.selText = [what stringByAppendingString:@"　…"];
    [self render];
    BOOL cloud = isCloudPath(paths[0]);
    dispatch_async(self.selQueue, ^{
        if (gen != self.generation) return;
        Usage t = {0};
        for (NSString *p in paths) {
            Usage u = measurePath(p);
            t.cloud += u.cloud; t.local += u.local; t.files += u.files; t.cloudOnly += u.cloudOnly; t.unknown += u.unknown;
            if (gen != self.generation) return;
        }
        NSString *text, *shortT;
        NSString *unkSuffix = t.unknown > 0
            ? [NSString stringWithFormat:L(@"（不明 %@件）", @" (%@ unknown)"), num(t.unknown)]
            : @"";
        if (t.files == 0 && t.unknown > 0) {
            text = [NSString stringWithFormat:L(@"%@　　容量を取得できません%@", @"%@  Size unavailable%@"), what, unkSuffix];
            shortT = L(@"☁︎ 取得不可", @"☁︎ Unavailable");
        } else if (cloud) {
            BOOL atRoot = paths.count == 1 && r0 && [paths[0] isEqualToString:r0];
            NSString *plan = nil; uint64_t cap = [rootLabel isEqualToString:@"Dropbox"] ? dropboxPlanBytes(&plan) : 0;
            NSMutableString *s = (atRoot && cap)
                ? [NSMutableString stringWithFormat:L(@"Dropbox　使用 %@ / %@（%.0f%%）　残り %@　　｜　　このMacに %@%@",
                                                      @"Dropbox  Used %@ / %@ (%.0f%%)  Free %@  |  Local %@%@"),
                     fmtBin(t.cloud), fmtBin(cap), 100.0 * t.cloud / cap,
                     (t.cloud >= 0 && (uint64_t)t.cloud < cap) ? fmtBin(cap - (uint64_t)t.cloud) : @"0", fmt(t.local), unkSuffix]
                : atRoot
                ? [NSMutableString stringWithFormat:L(@"%@ に保存している量　%@　／　うち このMacに %@%@",
                                                      @"%@ Cloud %@ / Local %@%@"), what, fmt(t.cloud), fmt(t.local), unkSuffix]
                : [NSMutableString stringWithFormat:L(@"%@　　クラウド %@　／　Mac %@%@",
                                                      @"%@  Cloud %@ / Local %@%@"), what, fmt(t.cloud), fmt(t.local), unkSuffix];
            text = s;
            shortT = [NSString stringWithFormat:@"☁︎ %@ · 💻 %@", fmt(t.cloud), fmt(t.local)];
        } else {
            text = [NSString stringWithFormat:L(@"%@　　Mac %@%@", @"%@  Local %@%@"), what, fmt(t.local), unkSuffix];
            shortT = [NSString stringWithFormat:@"💻 %@", fmt(t.local)];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (gen != self.generation) return;
            self.selText = text; self.shortText = shortT;
            [self render];
        });
    });
}

- (void)refreshRootFor:(NSString *)path {
    NSString *label = nil;
    NSString *root = path ? cloudRoot(path, &label) : nil;
    self.selIsRoot = root && [path isEqualToString:root];
    [self refreshQuota:root label:label];
    if (!root) {
        self.rootText = @"";
        [self render];
        return;
    }
    NSValue *v = self.rootCache[root];
    if (v) {
        Usage u; [v getValue:&u size:sizeof(u)];
        self.rootText = [NSString stringWithFormat:L(@"%@全体　%@　／　Mac %@", @"%@ Total %@ / Local %@"), label, fmt(u.cloud), fmt(u.local)];
    } else {
        self.rootText = [label stringByAppendingString:L(@"全体　…", @" Total …")];
    }
    [self render];
    NSDate *at = self.rootTime[root];
    if ([self.rootBusy containsObject:root] || (at && -at.timeIntervalSinceNow < 300)) return;
    [self.rootBusy addObject:root];
    dispatch_async(self.rootQueue, ^{
        Usage u = measurePath(root);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.rootCache[root] = [NSValue valueWithBytes:&u objCType:@encode(Usage)];
            self.rootTime[root] = [NSDate date];
            [self.rootBusy removeObject:root];
            [self refreshRootFor:path];
        });
    });
}

- (void)refreshQuota:(NSString *)root label:(NSString *)label {
    if (![label isEqualToString:@"Google Drive"]) { self.quotaText = nil; return; }
    if ([root isEqualToString:self.quotaRoot] && self.quotaAt && -self.quotaAt.timeIntervalSinceNow < 120) return;
    NSString *email = [root.lastPathComponent hasPrefix:@"GoogleDrive-"] ? [root.lastPathComponent substringFromIndex:12] : nil;
    uint64_t limit = 0, used = 0;
    self.quotaRoot = root; self.quotaAt = [NSDate date];
    self.quotaText = googleQuota(email, &limit, &used) && limit
        ? [NSString stringWithFormat:L(@"保存容量　%@ / %@ 使用", @"Quota %@ / %@ used"), fmtBin(used), fmtBin(limit)] : nil;
}

- (void)render {
    NSString *disk = [L(@"Macの空き ", @"Disk Free ") stringByAppendingString:[self diskFree]];
    self.label.stringValue = self.selText;
    NSMutableArray *right = [NSMutableArray new];
    if (self.rootText.length && !self.selIsRoot) [right addObject:self.rootText];
    if (self.quotaText.length) [right addObject:self.quotaText];
    self.label2.stringValue = [right componentsJoinedByString:@"　　｜　　"];
    self.item.button.title = self.shortText.length ? self.shortText : @"☁︎";
    self.selItem.title = self.selText.length ? self.selText : L(@"Finder で選ぶと表示します", @"Select items in Finder");
    self.rootItem.title = self.rootText.length ? self.rootText : L(@"（クラウドの外）", @"(Outside cloud storage)");
    self.diskItem.title = disk;
}

- (void)placeStrip:(NSString *)bounds {
    NSArray *b = [bounds componentsSeparatedByString:@","];
    if (!self.stripOn || b.count != 4) { [self.strip orderOut:nil]; return; }
    CGFloat l = [b[0] doubleValue], t = [b[1] doubleValue], r = [b[2] doubleValue], bot = [b[3] doubleValue];
    CGFloat H = NSScreen.screens.firstObject.frame.size.height;
    CGFloat h = 30, w = MAX(r - l - 16, 300);
    NSRect frame = NSMakeRect(l + 8, H - bot - h - 4, w, h);       // 窓のすぐ下
    NSScreen *scr = nil;
    for (NSScreen *s in NSScreen.screens) if (NSPointInRect(NSMakePoint(l + 10, H - t - 10), s.frame)) scr = s;
    if (!scr) scr = NSScreen.mainScreen;
    if (frame.origin.y < NSMinY(scr.visibleFrame)) frame.origin.y = H - bot + 32; // 下に余白がなければ窓の下端（ステータスバーの上）に重ねる
    [self.strip setFrame:frame display:YES];
    CGFloat rw = self.label2.stringValue.length ? MIN(frame.size.width * 0.6, 560) : 0;
    self.label2.frame = NSMakeRect(frame.size.width - rw - 12, 7, rw, 16);
    self.label.frame = NSMakeRect(12, 6, frame.size.width - rw - 36, 18);
    [self.strip orderFrontRegardless];
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        kGoogleExts = @[@"gdoc", @"gsheet", @"gslides", @"gdraw", @"gform", @"gsite", @"gmap", @"gtable", @"gjam", @"gshortcut"];
        if (setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS,
                           IOPOL_MATERIALIZE_DATALESS_FILES_OFF) != 0) {
            fprintf(stderr, "dataless policy failed\n");
            return 1;
        }
        if (argc > 1 && strcmp(argv[1], "--dropbox-plan") == 0) {
            NSString *pn = nil; uint64_t c = dropboxPlanBytes(&pn);
            printf("%s %s\n", pn.UTF8String ?: "?", fmtBin(c).UTF8String);
            return 0;
        }
        if (argc > 1 && strcmp(argv[1], "--quota") == 0) {
            uint64_t l = 0, u = 0;
            BOOL ok = googleQuota(argc > 2 ? [NSString stringWithUTF8String:argv[2]] : nil, &l, &u);
            printf("%s used=%s limit=%s\n", ok ? "ok" : "ng", fmtBin(u).UTF8String, fmtBin(l).UTF8String);
            return 0;
        }
        if (argc > 2 && strcmp(argv[1], "--print") == 0) {
            for (int i = 2; i < argc; i++) {
                Usage u = measurePath([NSString stringWithUTF8String:argv[i]]);
                printf("%s\tcloud=%s\tlocal=%s\tfiles=%lu\tcloudOnly=%lu\tunknown=%lu\n", argv[i],
                       fmt(u.cloud).UTF8String, fmt(u.local).UTF8String,
                       (unsigned long)u.files, (unsigned long)u.cloudOnly, (unsigned long)u.unknown);
            }
            return 0;
        }
        NSApplication *app = [NSApplication sharedApplication];
        Meter *m = [Meter new];
        app.delegate = m;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [app run];
    }
    return 0;
}
