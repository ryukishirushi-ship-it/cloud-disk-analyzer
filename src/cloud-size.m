#import <AppKit/AppKit.h>
#include <errno.h>
#include <fts.h>
#include <sys/resource.h>
#include <sys/stat.h>

static NSString *formatSize(int64_t bytes) {
    NSByteCountFormatter *formatter = [NSByteCountFormatter new];
    formatter.countStyle = NSByteCountFormatterCountStyleDecimal;
    formatter.includesActualByteCount = YES;
    return [formatter stringFromByteCount:bytes];
}

static NSString *measure(char *path) {
    char *paths[] = {path, NULL};
    FTS *tree = fts_open(paths, FTS_PHYSICAL | FTS_NOCHDIR, NULL);
    int64_t bytes = 0;
    NSUInteger files = 0, cloudOnly = 0, unavailable = 0;
    if (tree) {
        for (;;) {
            errno = 0;
            FTSENT *item = fts_read(tree);
            if (!item) {
                if (errno) unavailable++;
                break;
            }
            switch (item->fts_info) {
                case FTS_D: {
                    // Apple TN3150: Do not descend into dataless (undownloaded) directories
                    if (item->fts_statp && (item->fts_statp->st_flags & SF_DATALESS) != 0) {
                        cloudOnly++;
                        unavailable++;
                        fts_set(tree, item, FTS_SKIP);
                    }
                    break;
                }
                case FTS_F: {
                    NSString *name = [NSFileManager.defaultManager
                        stringWithFileSystemRepresentation:item->fts_name length:item->fts_namelen];
                    NSString *extension = name.pathExtension.lowercaseString;
                    BOOL googleDocument = [@[@"gdoc", @"gsheet", @"gslides", @"gdraw", @"gform",
                        @"gsite", @"gmap", @"gtable", @"gjam", @"gshortcut"] containsObject:extension];
                    const struct stat *metadata = item->fts_statp;
                    BOOL dataless = (metadata->st_flags & SF_DATALESS) != 0;
                    if (dataless) cloudOnly++;
                    if (googleDocument || (dataless && metadata->st_size == 0)) {
                        unavailable++;
                    } else {
                        bytes += metadata->st_size;
                        files++;
                    }
                    break;
                }
                case FTS_DNR:
                case FTS_ERR:
                case FTS_NS:
                case FTS_DC:
                case FTS_SL:
                case FTS_SLNONE:
                case FTS_DEFAULT:
                    if (item->fts_errno == EDEADLK) cloudOnly++;
                    unavailable++;
                    break;
            }
        }
        fts_close(tree);
    } else {
        unavailable++;
    }

    NSString *name = [NSFileManager.defaultManager
        stringWithFileSystemRepresentation:path length:strlen(path)].lastPathComponent;
    NSString *size = unavailable
        ? (files ? [@"取得できた分 " stringByAppendingString:formatSize(bytes)] : @"容量を取得できません")
        : formatSize(bytes);
    NSMutableString *line = [NSMutableString stringWithFormat:@"%@\n%@ · 計測 %lu ファイル",
        name, size, (unsigned long)files];
    if (cloudOnly) [line appendFormat:@" · 未ダウンロード %lu 件", (unsigned long)cloudOnly];
    if (unavailable) [line appendFormat:@"\n集計できなかった項目 %lu 件（フォルダ内の未確認項目を含む場合があります）",
        (unsigned long)unavailable];
    return line;
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        BOOL cli = argc > 1 && strcmp(argv[1], "--print") == 0;
        int first = cli ? 2 : 1;
        NSMutableString *report = [NSMutableString string];
        if (setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS,
                           IOPOL_MATERIALIZE_DATALESS_FILES_OFF) != 0) {
            [report appendString:@"ダウンロードを抑止できなかったため、計測を中止しました。"];
        } else if (first == argc) {
            [report appendString:@"Finderでファイルまたはフォルダを選択してください。"];
        } else {
            for (int i = first; i < argc; i++) {
                if (i > first) [report appendString:@"\n\n"];
                [report appendString:measure(argv[i])];
            }
        }
        if (cli) {
            puts(report.UTF8String);
            return 0;
        }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"クラウド容量を確認";
        alert.informativeText = @"ファイルの公称サイズを表示します。サービスの課金容量とは異なる場合があります。";
        [alert addButtonWithTitle:@"閉じる"];
        NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, 460, 190)];
        scroll.hasVerticalScroller = YES;
        scroll.borderType = NSBezelBorder;
        NSTextView *view = [[NSTextView alloc] initWithFrame:scroll.contentView.bounds];
        view.editable = NO;
        view.autoresizingMask = NSViewWidthSizable;
        view.textContainerInset = NSMakeSize(8, 8);
        view.font = [NSFont systemFontOfSize:13];
        view.string = report;
        scroll.documentView = view;
        alert.accessoryView = scroll;
        [NSApp activate];
        [alert runModal];
    }
    return 0;
}
