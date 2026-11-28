import UIKit
import AVFoundation

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = PlayerViewController()
        window.makeKeyAndVisible()
        self.window = window
        return true
    }

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return .landscape
    }
}

final class PlayerViewController: UIViewController {
    private let streamURL = "https://zabava-htlive.cdn.ngenix.net/hls/CH_PERETZ/variant.m3u8"
    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var observedItem: AVPlayerItem?
    private var retryScheduled = false
    private let message = UILabel()

    override var prefersStatusBarHidden: Bool { return true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        UIApplication.shared.isIdleTimerDisabled = true
        message.textColor = .white
        message.textAlignment = .center
        message.numberOfLines = 0
        message.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        message.text = "ПЕРЕЦ TV\nПодключение к эфиру…"
        message.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(message)
        NSLayoutConstraint.activate([
            message.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            message.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            message.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            message.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24)
        ])
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Continue with the default audio session.
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if player == nil { startStream() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        playerLayer?.frame = view.bounds
    }

    private func startStream() {
        guard let url = URL(string: streamURL) else {
            message.isHidden = false
            message.text = "Неверный адрес трансляции"
            return
        }
        retryScheduled = false
        message.isHidden = false
        message.text = "ПЕРЕЦ TV\nПодключение к эфиру…"

        let item = AVPlayerItem(url: url)
        let avPlayer = AVPlayer(playerItem: item)
        let layer = AVPlayerLayer(player: avPlayer)
        layer.videoGravity = .resizeAspectFill
        view.layer.insertSublayer(layer, at: 0)
        layer.frame = view.bounds
        player = avPlayer
        playerLayer = layer

        observedItem = item
        item.addObserver(self, forKeyPath: "status", options: [.initial, .new], context: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(playbackStalled),
            name: .AVPlayerItemPlaybackStalled, object: item)
        NotificationCenter.default.addObserver(self, selector: #selector(playbackFailed),
            name: .AVPlayerItemFailedToPlayToEndTime, object: item)
        avPlayer.play()
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        guard keyPath == "status", let item = object as? AVPlayerItem else {
            super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)
            return
        }
        if item.status == .readyToPlay {
            message.isHidden = true
            player?.play()
        } else if item.status == .failed {
            scheduleReconnect()
        }
    }

    @objc private func playbackStalled() {
        message.isHidden = false
        message.text = "Восстанавливаем соединение…"
        scheduleReconnect()
    }

    @objc private func playbackFailed() {
        scheduleReconnect()
    }

    private func scheduleReconnect() {
        guard !retryScheduled else { return }
        retryScheduled = true
        message.isHidden = false
        message.text = "Нет сигнала. Повторное подключение…"
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self = self else { return }
            self.removeItemObserver()
            self.player?.pause()
            self.playerLayer?.removeFromSuperlayer()
            self.player = nil
            self.playerLayer = nil
            self.startStream()
        }
    }

    private func removeItemObserver() {
        if let item = observedItem {
            item.removeObserver(self, forKeyPath: "status")
            observedItem = nil
        }
    }

    deinit {
        if let item = observedItem { item.removeObserver(self, forKeyPath: "status") }
        NotificationCenter.default.removeObserver(self)
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
