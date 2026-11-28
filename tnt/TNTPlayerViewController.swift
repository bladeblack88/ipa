import UIKit
import AVFoundation

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = TNTPlayerViewController()
        window.makeKeyAndVisible()
        self.window = window
        return true
    }

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        return .landscape
    }
}

final class TNTPlayerViewController: UIViewController {
    private let streamURL = "https://zabava-htlive.cdn.ngenix.net/hls/CH_TNT/variant.m3u8"
    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var statusObservation: NSKeyValueObservation?
    private var retryWork: DispatchWorkItem?
    private let message = UILabel()

    override var prefersStatusBarHidden: Bool { return true }
    override var prefersHomeIndicatorAutoHidden: Bool { return true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        UIApplication.shared.isIdleTimerDisabled = true

        message.textColor = .white
        message.textAlignment = .center
        message.numberOfLines = 0
        message.font = .systemFont(ofSize: 17, weight: .medium)
        message.text = "ТНТ\nПодключение к эфиру…"
        message.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(message)
        NSLayoutConstraint.activate([
            message.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            message.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            message.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            message.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24)
        ])

        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { }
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
            message.text = "Неверный адрес трансляции"
            return
        }
        message.isHidden = false
        message.text = "ТНТ\nПодключение к эфиру…"

        // NGENIX playlist is commonly distributed for the WINK client.
        let headers = ["User-Agent": "Wink/1.0"]
        let asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = 5

        let avPlayer = AVPlayer(playerItem: item)
        avPlayer.automaticallyWaitsToMinimizeStalling = true
        let layer = AVPlayerLayer(player: avPlayer)
        layer.videoGravity = .resizeAspect
        view.layer.insertSublayer(layer, at: 0)
        layer.frame = view.bounds
        player = avPlayer
        playerLayer = layer

        statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] observed, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if observed.status == .readyToPlay {
                    self.message.isHidden = true
                    avPlayer.play()
                } else if observed.status == .failed {
                    self.reconnect()
                }
            }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(stalled),
            name: .AVPlayerItemPlaybackStalled, object: item)
        NotificationCenter.default.addObserver(self, selector: #selector(failed),
            name: .AVPlayerItemFailedToPlayToEndTime, object: item)
        avPlayer.play()
    }

    @objc private func stalled() { reconnect() }
    @objc private func failed() { reconnect() }

    private func reconnect() {
        guard retryWork == nil else { return }
        message.isHidden = false
        message.text = "Нет сигнала. Повторное подключение…"
        let work = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.statusObservation = nil
            self.player?.pause()
            self.playerLayer?.removeFromSuperlayer()
            self.player = nil
            self.playerLayer = nil
            self.retryWork = nil
            self.startStream()
        }
        retryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }

    deinit {
        retryWork?.cancel()
        statusObservation = nil
        NotificationCenter.default.removeObserver(self)
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
