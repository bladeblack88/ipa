#!/usr/bin/env python3
import json, os, re, html
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
channels = json.loads((ROOT / "channels.json").read_text(encoding="utf-8"))
(ROOT / "channels").mkdir(exist_ok=True)
targets = []
for c in channels:
    folder = ROOT / "channels" / c["id"]
    assets = folder / "Assets.xcassets" / "AppIcon.appiconset"
    assets.mkdir(parents=True, exist_ok=True)
    source = r"""#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>

@interface PlayerViewController : UIViewController
@property(nonatomic,strong) AVPlayer *player;
@property(nonatomic,strong) AVPlayerLayer *playerLayer;
@property(nonatomic,strong) AVPlayerItem *item;
@property(nonatomic,strong) UILabel *message;
@property(nonatomic,copy) NSString *streamURL;
@property(nonatomic,copy) NSString *channelName;
@property(nonatomic,assign) BOOL retryScheduled;
@end

@implementation PlayerViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    self.streamURL = @"__URL__";
    self.channelName = @"__NAME__";
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    self.message = [[UILabel alloc] initWithFrame:CGRectZero];
    self.message.textColor = [UIColor whiteColor];
    self.message.textAlignment = NSTextAlignmentCenter;
    self.message.numberOfLines = 0;
    self.message.font = [UIFont systemFontOfSize:19 weight:UIFontWeightMedium];
    self.message.text = [NSString stringWithFormat:@"%@\\nПодключение к эфиру…", self.channelName];
    self.message.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.message];
    [NSLayoutConstraint activateConstraints:@[
        [self.message.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.message.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [self.message.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:24],
        [self.message.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-24]
    ]];
    NSError *error = nil;
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:&error];
    [[AVAudioSession sharedInstance] setActive:YES error:&error];
}
- (BOOL)prefersStatusBarHidden { return YES; }
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.player) [self startStream];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.playerLayer.frame = self.view.bounds;
}
- (void)startStream {
    self.retryScheduled = NO;
    self.message.hidden = NO;
    self.message.text = [NSString stringWithFormat:@"%@\\nПодключение к эфиру…", self.channelName];
    NSURL *url = [NSURL URLWithString:self.streamURL];
    if (!url) { self.message.text = @"Неверный адрес трансляции"; return; }
    self.item = [AVPlayerItem playerItemWithURL:url];
    self.player = [AVPlayer playerWithPlayerItem:self.item];
    self.playerLayer = [AVPlayerLayer playerLayerWithPlayer:self.player];
    self.playerLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    self.playerLayer.frame = self.view.bounds;
    [self.view.layer insertSublayer:self.playerLayer atIndex:0];
    [self.item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionInitial|NSKeyValueObservingOptionNew context:NULL];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reconnect) name:AVPlayerItemPlaybackStalledNotification object:self.item];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reconnect) name:AVPlayerItemFailedToPlayToEndTimeNotification object:self.item];
    [self.player play];
}
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if ([keyPath isEqualToString:@"status"] && object == self.item) {
        AVPlayerItemStatus status = self.item.status;
        if (status == AVPlayerItemStatusReadyToPlay) { self.message.hidden = YES; [self.player play]; }
        else if (status == AVPlayerItemStatusFailed) [self reconnect];
    } else [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
}
- (void)reconnect {
    if (self.retryScheduled) return;
    self.retryScheduled = YES;
    self.message.hidden = NO;
    self.message.text = @"Нет сигнала. Повторное подключение…";
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self removeItemObserver];
        [self.player pause];
        [self.playerLayer removeFromSuperlayer];
        self.player = nil;
        self.playerLayer = nil;
        [self startStream];
    });
}
- (void)removeItemObserver {
    if (self.item) {
        @try { [self.item removeObserver:self forKeyPath:@"status"]; } @catch (NSException *exception) {}
        self.item = nil;
    }
}
- (void)dealloc {
    [self removeItemObserver];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [UIApplication sharedApplication].idleTimerDisabled = NO;
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = [[PlayerViewController alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}
- (UIInterfaceOrientationMask)application:(UIApplication *)application supportedInterfaceOrientationsForWindow:(UIWindow *)window {
    return UIInterfaceOrientationMaskLandscape;
}
@end
int main(int argc, char * argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class])); }
}
""".replace("__URL__", "https://zabava-htlive.cdn.ngenix.net/hls/" + c["channel"] + "/variant.m3u8").replace("__NAME__", c["name"])
    (folder / "main.m").write_text(source, encoding="utf-8")
    (assets / "Contents.json").write_text(json.dumps({"images":[{"filename":"AppIcon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}},ensure_ascii=False,indent=2),encoding="utf-8")
    plist = """<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0"><dict><key>CFBundleDisplayName</key><string>""" + html.escape(c["name"]) + """</string><key>UILaunchScreen</key><dict/><key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationLandscapeLeft</string><string>UIInterfaceOrientationLandscapeRight</string></array></dict></plist>\n"""
    (folder / "Info.plist").write_text(plist, encoding="utf-8")
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><rect width="1024" height="1024" rx="190" fill="#{c["color"]}"/><circle cx="512" cy="512" r="385" fill="none" stroke="#ffffff" stroke-opacity=".20" stroke-width="24"/><text x="512" y="555" text-anchor="middle" dominant-baseline="middle" font-family="Arial,sans-serif" font-size="{220 if len(c["short"])<7 else 150}" font-weight="900" fill="#ffffff">{html.escape(c["short"])}</text><path d="M170 790H854" stroke="#fff" stroke-opacity=".5" stroke-width="14" stroke-linecap="round"/></svg>'''
    (folder / "icon.svg").write_text(svg, encoding="utf-8")
    product = "TV" + re.sub(r"[^A-Za-z0-9]", "", c["id"]).capitalize()
    bundle = "tv.bladeblack88." + c["id"].replace("-", "")
    targets.append((product, c, bundle))
lines = [
"name: ChannelTV",
"options:",
"  bundleIdPrefix: tv.bladeblack88",
"  deploymentTarget:",
"    iOS: \"9.3\"",
"targets:"
]
for product,c,bundle in targets:
    folder = "channels/" + c["id"]
    lines += [
"  " + product + ":",
"    type: application",
"    platform: iOS",
"    deploymentTarget: \"9.3\"",
"    sources:",
"      - path: " + folder,
"        excludes:",
"          - icon.svg",
"    info:",
"      path: " + folder + "/Info.plist",
"    settings:",
"      base:",
"        PRODUCT_BUNDLE_IDENTIFIER: " + bundle,
"        PRODUCT_NAME: " + product,
"        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon",
"        TARGETED_DEVICE_FAMILY: \"2\"",
"        SWIFT_VERSION: \"5.0\"",
"        IPHONEOS_DEPLOYMENT_TARGET: \"9.3\"",
"        CODE_SIGN_STYLE: Automatic"
]
(ROOT / "project.yml").write_text("\n".join(lines)+"\n",encoding="utf-8")
page = '''<!doctype html><html lang="ru"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="theme-color" content="#111"><title>ТВ-приложения для iPad</title><style>*{box-sizing:border-box}body{margin:0;padding:24px 14px;background:#101014;color:#fff;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif}main{max-width:680px;margin:4vh auto;padding:24px;background:#1b1b22;border:1px solid #34343e;border-radius:20px}h1{text-align:center}.intro{text-align:center;color:#aaa;line-height:1.5}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(230px,1fr));gap:12px}.app{padding:14px;background:#25252e;border:1px solid #3b3b47;border-radius:14px}.app h2{margin:0 0 10px;font-size:18px}.app a{display:block;text-align:center;padding:12px;border-radius:10px;background:#315fc4;color:white;text-decoration:none;font-weight:700}.note{font-size:12px;line-height:1.6;color:#999;text-align:center;margin-top:22px}</style></head><body><main><h1>ТВ-приложения для iPad</h1><p class="intro">Отдельное приложение для каждого канала.<br>Целевые версии: iOS 9.3.5 и iOS 12.5.8.</p><div class="grid">'''
for product,c,bundle in targets:
    page += '<section class="app"><h2>' + html.escape(c["name"]) + '</h2><a href="https://github.com/bladeblack88/ipa/releases/download/latest/' + product + '-unsigned.ipa">Скачать ' + html.escape(c["name"]) + '</a></section>'
page += '''</div><p class="note">IPA-файлы не подписаны. Для установки на джейлбрейк-устройство нужны AppSync Unified и совместимый установщик, например Filza. Минимальную iOS-версию необходимо подтвердить установкой и запуском на устройстве.</p></main></body></html>'''
(ROOT / "index.html").write_text(page,encoding="utf-8")
