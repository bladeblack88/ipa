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
    private var itemObservation: NSKeyValueObservation?
    private var retryScheduled = false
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
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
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
        item.preferredForwardBufferDuration = 5
        let avPlayer = AVPlayer(playerItem: item)
        avPlayer.automaticallyWaitsToMinimizeStalling = true
        let layer = AVPlayerLayer(player: avPlayer)
        layer.videoGravity = .resizeAspectFill
        view.layer.insertSublayer(layer, at: 0)
        layer.frame = view.bounds
        player = avPlayer
        playerLayer = layer

        itemObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] observedItem, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                switch observedItem.status {
                case .readyToPlay:
                    self.message.isHidden = true
                    avPlayer.play()
                case .failed:
                    self.scheduleReconnect()
                default:
                    break
                }
            }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(playbackStalled),
            name: .AVPlayerItemPlaybackStalled, object: item)
        NotificationCenter.default.addObserver(self, selector: #selector(playbackFailed),
            name: .AVPlayerItemFailedToPlayToEndTime, object: item)
        avPlayer.play()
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
            self.itemObservation = nil
            self.player?.pause()
            self.playerLayer?.removeFromSuperlayer()
            self.player = nil
            self.playerLayer = nil
            self.startStream()
        }
    }

    deinit {
        itemObservation = nil
        NotificationCenter.default.removeObserver(self)
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
