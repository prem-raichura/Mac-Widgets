// Tells MAC Widgets what is playing on this Mac, in any app that shows up in Control Center.
//
// macOS keeps this from apps since version 15.4, but not from its own /usr/bin/perl. The app starts perl with
// this library, which writes one line of JSON for every change and reads commands, one word a line. It keeps
// nothing, has no network code, and ends as soon as the app does.

#import <CommonCrypto/CommonDigest.h>
#import <Foundation/Foundation.h>
#import <dlfcn.h>

typedef void (*Register)(dispatch_queue_t);
typedef void (*GetInfo)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*GetPlaying)(dispatch_queue_t, void (^)(Boolean));
typedef void (*GetClient)(dispatch_queue_t, void (^)(id));
typedef Boolean (*Send)(int, CFDictionaryRef);

static dispatch_queue_t queue;
static GetInfo getInfo;
static GetPlaying getPlaying;
static GetClient getClient;
static Send sendCommand;
static NSDictionary *lastState;
static NSString *lastCover;
static BOOL isWaiting;
static dispatch_source_t input;   // Kept here, because it goes away without an owner.

static void writeLine(NSDictionary *line) {
    NSData *json = [NSJSONSerialization dataWithJSONObject:line options:0 error:nil];
    if (!json) return;
    fwrite(json.bytes, 1, json.length, stdout);
    fputc('\n', stdout);
    fflush(stdout);
}

static id field(NSDictionary *info, NSString *name, Class kind) {
    id value = info[[@"kMRMediaRemoteNowPlayingInfo" stringByAppendingString:name]];
    return [value isKindOfClass:kind] ? value : nil;
}

static void setText(NSMutableDictionary *state, NSString *key, NSString *text) {
    if (text.length == 0) return;
    // Never in the middle of an emoji. Half a character cannot be written as JSON.
    NSUInteger end = text.length > 400 ? [text rangeOfComposedCharacterSequenceAtIndex:400].location : text.length;
    state[key] = [text substringToIndex:end];
}

static void setNumber(NSMutableDictionary *state, NSString *key, NSNumber *number) {
    if (number && isfinite(number.doubleValue) && number.doubleValue >= 0) state[key] = @(number.doubleValue);
}

/// The same for equal pictures only, whatever their format.
static NSString *nameOf(NSData *picture) {
    if (picture.length == 0 || picture.length > 8 * 1024 * 1024) return @"";
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(picture.bytes, (CC_LONG)picture.length, digest);
    return [[NSData dataWithBytes:digest length:12] base64EncodedStringWithOptions:0];
}

/// The app a person knows. A web page plays in a helper, whose parent is the browser.
static NSString *playerOf(id client) {
    for (NSString *name in @[ @"parentApplicationBundleIdentifier", @"bundleIdentifier" ]) {
        if (![client respondsToSelector:NSSelectorFromString(name)]) continue;
        id value = [client valueForKey:name];
        if ([value isKindOfClass:NSString.class] && [value length] > 0) return value;
    }
    return nil;
}

static void report(void) {
    isWaiting = NO;
    getClient(queue, ^(id client) {
        getPlaying(queue, ^(Boolean playing) {
            getInfo(queue, ^(CFDictionaryRef answer) {
                NSDictionary *info = (__bridge NSDictionary *)answer;
                NSMutableDictionary *state = [NSMutableDictionary dictionary];
                setText(state, @"title", field(info, @"Title", NSString.class));
                if (state[@"title"]) {
                    setText(state, @"artist", field(info, @"Artist", NSString.class));
                    setText(state, @"album", field(info, @"Album", NSString.class));
                    setText(state, @"player", playerOf(client));
                    setNumber(state, @"duration", field(info, @"Duration", NSNumber.class));
                    setNumber(state, @"elapsed", field(info, @"ElapsedTime", NSNumber.class));
                    NSDate *measured = field(info, @"Timestamp", NSDate.class);
                    if (measured) setNumber(state, @"measured", @(measured.timeIntervalSince1970));
                    setNumber(state, @"rate", field(info, @"PlaybackRate", NSNumber.class));
                    state[@"playing"] = playing ? @YES : @NO;
                }
                NSData *cover = field(info, @"ArtworkData", NSData.class);
                NSString *mark = nameOf(cover);
                if (state[@"title"]) state[@"cover"] = mark;
                if ([state isEqualToDictionary:lastState]) return;
                lastState = [state copy];
                // The picture is large, so it is only sent when it is a new one.
                if (mark.length > 0 && ![mark isEqualToString:lastCover]) {
                    state[@"picture"] = [cover base64EncodedStringWithOptions:0];
                }
                lastCover = mark;
                writeLine(state);
            });
        });
    });
}

/// Players report one change in several steps.
static void reportSoon(void) {
    if (isWaiting) return;
    isWaiting = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), queue, ^{ report(); });
}

static void obey(NSString *word) {
    NSDictionary *commands = @{ @"playPause" : @2, @"next" : @4, @"previous" : @5 };
    NSNumber *command = commands[word];
    // Without a song, macOS would open the Music app.
    if (command && lastState[@"title"]) sendCommand(command.intValue, NULL);
}

static void readCommands(void) {
    static NSMutableString *rest;
    rest = [NSMutableString string];
    input = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, STDIN_FILENO, 0, queue);
    dispatch_source_set_event_handler(input, ^{
        char bytes[256];
        ssize_t count = read(STDIN_FILENO, bytes, sizeof bytes);
        if (count <= 0) exit(0);   // The app has ended.
        NSString *text = [[NSString alloc] initWithBytes:bytes length:(NSUInteger)count encoding:NSUTF8StringEncoding];
        if (text) [rest appendString:text];
        NSRange end;
        while ((end = [rest rangeOfString:@"\n"]).location != NSNotFound) {
            obey([rest substringToIndex:end.location]);
            [rest deleteCharactersInRange:NSMakeRange(0, end.location + 1)];
        }
        if (rest.length > 1000) [rest setString:@""];
    });
    dispatch_resume(input);
}

__attribute__((visibility("default"))) void media_bridge_run(void) {
    void *remote = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW);
    Register registerForChanges = remote ? (Register)dlsym(remote, "MRMediaRemoteRegisterForNowPlayingNotifications") : NULL;
    getInfo = remote ? (GetInfo)dlsym(remote, "MRMediaRemoteGetNowPlayingInfo") : NULL;
    getPlaying = remote ? (GetPlaying)dlsym(remote, "MRMediaRemoteGetNowPlayingApplicationIsPlaying") : NULL;
    getClient = remote ? (GetClient)dlsym(remote, "MRMediaRemoteGetNowPlayingClient") : NULL;
    sendCommand = remote ? (Send)dlsym(remote, "MRMediaRemoteSendCommand") : NULL;
    if (!registerForChanges || !getInfo || !getPlaying || !getClient || !sendCommand) exit(5);

    queue = dispatch_queue_create("local.macwidgets.media", DISPATCH_QUEUE_SERIAL);
    registerForChanges(queue);
    for (NSString *name in @[ @"InfoDidChange", @"ApplicationIsPlayingDidChange", @"ApplicationDidChange" ]) {
        [NSNotificationCenter.defaultCenter addObserverForName:[NSString stringWithFormat:@"kMRMediaRemoteNowPlaying%@Notification", name]
                                                        object:nil queue:nil usingBlock:^(__unused NSNotification *note) {
            dispatch_async(queue, ^{ reportSoon(); });
        }];
    }
    dispatch_async(queue, ^{
        readCommands();
        report();
    });
    dispatch_main();
}
