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
    (folder / "PlayerViewController.swift").write_text("import UIKit\nimport AVFoundation\n\n@UIApplicationMain\nfinal class AppDelegate: UIResponder, UIApplicationDelegate {\n    var window: UIWindow?\n    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {\n        let w = UIWindow(frame: UIScreen.main.bounds)\n        w.rootViewController = PlayerViewController()\n        w.makeKeyAndVisible()\n        window = w\n        return true\n    }\n    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask { return .landscape }\n}\n\nfinal class PlayerViewController: UIViewController {\n    private let streamURL = \"__URL__\"\n    private let channelName = \"__NAME__\"\n    private var player: AVPlayer?\n    private var playerLayer: AVPlayerLayer?\n    private var observedItem: AVPlayerItem?\n    private var retryScheduled = false\n    private let message = UILabel()\n    override var prefersStatusBarHidden: Bool { return true }\n\n    override func viewDidLoad() {\n        super.viewDidLoad()\n        view.backgroundColor = .black\n        UIApplication.shared.isIdleTimerDisabled = true\n        message.textColor = .white\n        message.textAlignment = .center\n        message.numberOfLines = 0\n        message.font = UIFont.systemFont(ofSize: 19, weight: .medium)\n        message.text = channelName + \"\\nПодключение к эфиру…\"\n        message.translatesAutoresizingMaskIntoConstraints = false\n        view.addSubview(message)\n        NSLayoutConstraint.activate([\n            message.centerXAnchor.constraint(equalTo: view.centerXAnchor),\n            message.centerYAnchor.constraint(equalTo: view.centerYAnchor),\n            message.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),\n            message.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24)\n        ])\n        do {\n            try AVAudioSession.sharedInstance().setCategory(AVAudioSessionCategoryPlayback)\n            try AVAudioSession.sharedInstance().setActive(true)\n        } catch { }\n    }\n\n    override func viewDidAppear(_ animated: Bool) {\n        super.viewDidAppear(animated)\n        if player == nil { startStream() }\n    }\n\n    override func viewDidLayoutSubviews() {\n        super.viewDidLayoutSubviews()\n        playerLayer?.frame = view.bounds\n    }\n\n    private func startStream() {\n        guard let url = URL(string: streamURL) else { message.text = \"Неверный адрес трансляции\"; return }\n        retryScheduled = false\n        message.isHidden = false\n        message.text = channelName + \"\\nПодключение к эфиру…\"\n        let item = AVPlayerItem(url: url)\n        let p = AVPlayer(playerItem: item)\n        let layer = AVPlayerLayer(player: p)\n        layer.videoGravity = .resizeAspect\n        view.layer.insertSublayer(layer, at: 0)\n        layer.frame = view.bounds\n        player = p\n        playerLayer = layer\n        observedItem = item\n        item.addObserver(self, forKeyPath: \"status\", options: [.initial, .new], context: nil)\n        NotificationCenter.default.addObserver(self, selector: #selector(stalled), name: NSNotification.Name.AVPlayerItemPlaybackStalled, object: item)\n        NotificationCenter.default.addObserver(self, selector: #selector(failed), name: NSNotification.Name.AVPlayerItemFailedToPlayToEndTime, object: item)\n        p.play()\n    }\n\n    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {\n        guard keyPath == \"status\", let item = object as? AVPlayerItem else {\n            super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)\n            return\n        }\n        if item.status == .readyToPlay { message.isHidden = true; player?.play() }\n        else if item.status == .failed { reconnect() }\n    }\n\n    @objc private func stalled() { reconnect() }\n    @objc private func failed() { reconnect() }\n\n    private func reconnect() {\n        if retryScheduled { return }\n        retryScheduled = true\n        message.isHidden = false\n        message.text = \"Нет сигнала. Повторное подключение…\"\n        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) { [weak self] in\n            guard let self = self else { return }\n            self.removeItemObserver()\n            self.player?.pause()\n            self.playerLayer?.removeFromSuperlayer()\n            self.player = nil\n            self.playerLayer = nil\n            self.startStream()\n        }\n    }\n\n    private func removeItemObserver() {\n        if let item = observedItem {\n            item.removeObserver(self, forKeyPath: \"status\")\n            observedItem = nil\n        }\n    }\n\n    deinit {\n        if let item = observedItem { item.removeObserver(self, forKeyPath: \"status\") }\n        NotificationCenter.default.removeObserver(self)\n        UIApplication.shared.isIdleTimerDisabled = false\n    }\n}".replace("__URL__", "https://zabava-htlive.cdn.ngenix.net/hls/" + c["channel"] + "/variant.m3u8").replace("__NAME__", c["name"]).replace("__SHORT__", c["short"]), encoding="utf-8")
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
