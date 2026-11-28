import UIKit
import AVFoundation
import AVKit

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
    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private let message = UILabel()

    override var prefersStatusBarHidden: Bool { return true }
    override var prefersHomeIndicatorAutoHidden: Bool { return true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        message.textColor = .white
        message.textAlignment = .center
        message.numberOfLines = 0
        message.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        message.text = "ПЕРЕЦ TV\nИсточник трансляции ещё не настроен"
        message.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(message)
        NSLayoutConstraint.activate([
            message.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            message.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            message.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            message.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startStreamIfConfigured()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        playerLayer?.frame = view.bounds
    }

    private func startStreamIfConfigured() {
        guard let rawURL = Bundle.main.object(forInfoDictionaryKey: "PERETS_STREAM_URL") as? String,
              let url = URL(string: rawURL),
              url.scheme == "https",
              !rawURL.contains("REPLACE_WITH") else {
            message.text = "ПЕРЕЦ TV\nДобавьте проверенный HTTPS HLS-адрес в настройку PERETS_STREAM_URL."
            return
        }

        message.isHidden = true
        let item = AVPlayerItem(url: url)
        let avPlayer = AVPlayer(playerItem: item)
        let layer = AVPlayerLayer(player: avPlayer)
        layer.videoGravity = .resizeAspect
        view.layer.insertSublayer(layer, at: 0)
        layer.frame = view.bounds
        player = avPlayer
        playerLayer = layer
        avPlayer.play()

        NotificationCenter.default.addObserver(self,
            selector: #selector(playbackFailed),
            name: .AVPlayerItemFailedToPlayToEndTime,
            object: item)
    }

    @objc private func playbackFailed() {
        message.isHidden = false
        message.text = "Не удалось открыть эфир. Проверьте адрес трансляции и подключение к интернету."
        player?.pause()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}
