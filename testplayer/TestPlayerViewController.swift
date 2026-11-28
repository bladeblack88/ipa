import UIKit
import AVFoundation

@UIApplicationMain
final class TestPlayerAppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = TestPlayerViewController()
        w.makeKeyAndVisible()
        window = w
        return true
    }
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask { .landscape }
}

final class TestPlayerViewController: UIViewController, UITextFieldDelegate {
    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var observedItem: AVPlayerItem?
    private let controls = UIView()
    private let urlField = UITextField()
    private let playButton = UIButton(type: .system)
    private let status = UILabel()
    private var retryWork: DispatchWorkItem?

    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        UIApplication.shared.isIdleTimerDisabled = true
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        buildControls()
    }

    private func buildControls() {
        controls.translatesAutoresizingMaskIntoConstraints = false
        controls.backgroundColor = UIColor(white: 0.08, alpha: 0.94)
        controls.layer.cornerRadius = 12
        view.addSubview(controls)

        urlField.translatesAutoresizingMaskIntoConstraints = false
        urlField.borderStyle = .roundedRect
        urlField.backgroundColor = .white
        urlField.textColor = .black
        urlField.font = .systemFont(ofSize: 15)
        urlField.autocapitalizationType = .none
        urlField.autocorrectionType = .no
        urlField.keyboardType = .URL
        urlField.returnKeyType = .go
        urlField.delegate = self
        urlField.placeholder = "Вставьте ссылку на .m3u8"
        urlField.text = UserDefaults.standard.string(forKey: "lastStreamURL") ?? ""
        controls.addSubview(urlField)

        playButton.translatesAutoresizingMaskIntoConstraints = false
        playButton.setTitle("ОТКРЫТЬ", for: .normal)
        playButton.setTitleColor(.white, for: .normal)
        playButton.titleLabel?.font = .boldSystemFont(ofSize: 15)
        playButton.backgroundColor = UIColor(red: 0.78, green: 0.12, blue: 0.12, alpha: 1)
        playButton.layer.cornerRadius = 8
        playButton.addTarget(self, action: #selector(openStream), for: .touchUpInside)
        controls.addSubview(playButton)

        status.translatesAutoresizingMaskIntoConstraints = false
        status.textColor = .white
        status.font = .systemFont(ofSize: 13)
        status.textAlignment = .center
        status.numberOfLines = 2
        status.text = "Вставьте адрес HLS-потока (.m3u8) и нажмите «Открыть»"
        controls.addSubview(status)

        NSLayoutConstraint.activate([
            controls.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            controls.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            controls.topAnchor.constraint(equalTo: view.topAnchor, constant: 14),
            urlField.leadingAnchor.constraint(equalTo: controls.leadingAnchor, constant: 12),
            urlField.topAnchor.constraint(equalTo: controls.topAnchor, constant: 12),
            urlField.bottomAnchor.constraint(equalTo: controls.bottomAnchor, constant: -12),
            urlField.heightAnchor.constraint(equalToConstant: 42),
            playButton.leadingAnchor.constraint(equalTo: urlField.trailingAnchor, constant: 10),
            playButton.trailingAnchor.constraint(equalTo: controls.trailingAnchor, constant: -12),
            playButton.centerYAnchor.constraint(equalTo: urlField.centerYAnchor),
            playButton.widthAnchor.constraint(equalToConstant: 112),
            playButton.heightAnchor.constraint(equalToConstant: 42),
            status.topAnchor.constraint(equalTo: urlField.bottomAnchor, constant: 6),
            status.leadingAnchor.constraint(equalTo: controls.leadingAnchor, constant: 10),
            status.trailingAnchor.constraint(equalTo: controls.trailingAnchor, constant: -10),
            status.bottomAnchor.constraint(equalTo: controls.bottomAnchor, constant: -6)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        playerLayer?.frame = view.bounds
    }

    @objc private func openStream() {
        urlField.resignFirstResponder()
        guard let raw = urlField.text?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: raw), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.host != nil else {
            status.text = "Неверная ссылка. Нужен полный адрес http:// или https://"
            return
        }
        UserDefaults.standard.set(raw, forKey: "lastStreamURL")
        retryWork?.cancel()
        removeItemObserver()
        player?.pause()
        playerLayer?.removeFromSuperlayer()
        let item = AVPlayerItem(url: url)
        let p = AVPlayer(playerItem: item)
        let layer = AVPlayerLayer(player: p)
        layer.videoGravity = .resizeAspectFill
        view.layer.insertSublayer(layer, at: 0)
        layer.frame = view.bounds
        player = p
        playerLayer = layer
        status.text = "Подключаемся…"
        observedItem = item
        item.addObserver(self, forKeyPath: "status", options: [.initial, .new], context: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(stalled), name: .AVPlayerItemPlaybackStalled, object: item)
        p.play()
    }

    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        guard keyPath == "status", let item = object as? AVPlayerItem else {
            super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)
            return
        }
        if item.status == .readyToPlay { status.text = "Эфир воспроизводится"; player?.play() }
        else if item.status == .failed { status.text = "Не удалось открыть поток: проверьте ссылку или формат" }
    }

    @objc private func stalled() {
        status.text = "Поток остановился. Проверьте соединение и нажмите «Открыть»"
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        openStream()
        return true
    }

    private func removeItemObserver() {
        if let item = observedItem {
            item.removeObserver(self, forKeyPath: "status")
            observedItem = nil
        }
    }

    deinit {
        retryWork?.cancel()
        if let item = observedItem { item.removeObserver(self, forKeyPath: "status") }
        NotificationCenter.default.removeObserver(self)
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
