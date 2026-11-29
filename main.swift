import AppKit
import AVFoundation
import AVKit
import ServiceManagement

// MARK: - Sound settings (off by default)
enum Audio {
    static var on: Bool {
        get { UserDefaults.standard.bool(forKey: "soundOn") }
        set { UserDefaults.standard.set(newValue, forKey: "soundOn") }
    }
    static var volume: Float {
        get { UserDefaults.standard.object(forKey: "volume") as? Float ?? 0.5 }
        set { UserDefaults.standard.set(newValue, forKey: "volume") }
    }
}

// MARK: - Desktop-level wallpaper window (one per screen)
final class WallpaperWindow: NSWindow {
    private(set) var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    let audible: Bool

    init(screen: NSScreen, url: URL?, audible: Bool = false) {
        self.audible = audible
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        backgroundColor = .black
        hasShadow = false
        setFrame(screen.frame, display: true)

        let view = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.black.cgColor
        contentView = view

        if let url {
            let q = AVQueuePlayer()
            q.isMuted = !(audible && Audio.on)
            q.volume = Audio.volume
            q.preventsDisplaySleepDuringVideoPlayback = false
            looper = AVPlayerLooper(player: q, templateItem: AVPlayerItem(url: url))
            let layer = AVPlayerLayer(player: q)
            layer.frame = view.bounds
            layer.videoGravity = .resizeAspectFill
            layer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            view.layer?.addSublayer(layer)
            q.play()
            player = q
        }
        orderFront(nil)
    }

    func applyAudio() { player?.isMuted = !(audible && Audio.on); player?.volume = Audio.volume }
    func stop() { player?.pause(); looper?.disableLooping(); player = nil; looper = nil; close() }
}

// MARK: - Control window (opened from the Dock icon)
final class ControlWindowController: NSWindowController, NSWindowDelegate {
    private let previewView = AVPlayerView()
    private var previewPlayer: AVQueuePlayer?
    private var previewLooper: AVPlayerLooper?
    private let nameLabel = NSTextField(labelWithString: "No video selected")
    let startPauseButton = NSButton(title: "Pause", target: nil, action: nil)
    private(set) var candidateURL: URL?
    var onSet: ((URL) -> Void)?
    var onStartPause: (() -> Void)?
    var onAudioChange: (() -> Void)?
    let soundCheck = NSButton(checkboxWithTitle: "Play sound", target: nil, action: nil)
    private let volumeSlider = NSSlider(value: 0.5, minValue: 0, maxValue: 1, target: nil, action: nil)

    init() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 520),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable],
                         backing: .buffered, defer: false)
        w.title = "LiveWall"
        w.minSize = NSSize(width: 520, height: 380)
        w.isReleasedWhenClosed = false
        w.center()
        super.init(window: w)
        w.delegate = self

        previewView.controlsStyle = .none
        previewView.videoGravity = .resizeAspectFill
        previewView.wantsLayer = true
        previewView.layer?.cornerRadius = 10
        previewView.layer?.masksToBounds = true
        previewView.layer?.backgroundColor = NSColor.black.cgColor

        nameLabel.lineBreakMode = .byTruncatingMiddle
        nameLabel.textColor = .secondaryLabelColor

        let choose = NSButton(title: "Choose Video…", target: self, action: #selector(choose))
        let set = NSButton(title: "Set as Wallpaper", target: self, action: #selector(setWallpaper))
        set.keyEquivalent = "\r"
        startPauseButton.target = self
        startPauseButton.action = #selector(startPause)
        let quit = NSButton(title: "Quit", target: NSApp, action: #selector(NSApplication.terminate(_:)))
        soundCheck.target = self
        soundCheck.action = #selector(soundToggled)
        soundCheck.state = Audio.on ? .on : .off
        volumeSlider.target = self
        volumeSlider.action = #selector(volumeChanged)
        volumeSlider.isContinuous = true
        volumeSlider.floatValue = Audio.volume
        volumeSlider.isEnabled = Audio.on
        volumeSlider.widthAnchor.constraint(equalToConstant: 160).isActive = true
        let speaker = NSImageView(image: NSImage(systemSymbolName: "speaker.wave.2.fill", accessibilityDescription: "Volume")!)
        let soundRow = NSStackView(views: [soundCheck, speaker, volumeSlider])
        soundRow.orientation = .horizontal
        soundRow.spacing = 8
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let buttons = NSStackView(views: [choose, set, spacer, startPauseButton, quit])
        buttons.orientation = .horizontal
        buttons.spacing = 10

        let stack = NSStackView(views: [previewView, nameLabel, soundRow, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        w.contentView = content
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            previewView.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: 16),
            previewView.trailingAnchor.constraint(equalTo: stack.trailingAnchor, constant: -16),
            buttons.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: 16),
            soundRow.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: 16),
            buttons.trailingAnchor.constraint(equalTo: stack.trailingAnchor, constant: -16),
            previewView.heightAnchor.constraint(equalTo: previewView.widthAnchor, multiplier: 9.0 / 16.0),
        ])
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    func preview(_ url: URL?) {
        candidateURL = url
        previewPlayer?.pause()
        previewLooper?.disableLooping()
        guard let url else {
            previewView.player = nil
            nameLabel.stringValue = "No video selected"
            return
        }
        let q = AVQueuePlayer()
        q.isMuted = true
        previewLooper = AVPlayerLooper(player: q, templateItem: AVPlayerItem(url: url))
        previewView.player = q
        previewPlayer = q
        q.play()
        nameLabel.stringValue = url.lastPathComponent
    }

    @objc func choose() {
        let panel = NSOpenPanel()
        panel.title = "Choose a video to preview"
        panel.prompt = "Preview"
        panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie]
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        panel.beginSheetModal(for: window!) { [weak self] r in
            if r == .OK, let url = panel.url { self?.preview(url) }
        }
    }
    @objc func setWallpaper() { if let u = candidateURL { onSet?(u) } else { choose() } }
    @objc func startPause() { onStartPause?() }
    @objc func soundToggled() { Audio.on = soundCheck.state == .on; syncAudio(); onAudioChange?() }
    @objc func volumeChanged() { Audio.volume = volumeSlider.floatValue; onAudioChange?() }
    func syncAudio() { soundCheck.state = Audio.on ? .on : .off; volumeSlider.isEnabled = Audio.on }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        previewPlayer?.play()
    }
    func windowWillClose(_ n: Notification) { previewPlayer?.pause() }
}

// MARK: - App
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var walls: [WallpaperWindow] = []
    private var paused = false
    private let control = ControlWindowController()
    private let pauseItem = NSMenuItem(title: "Pause", action: #selector(togglePause), keyEquivalent: "p")
    private let soundItem = NSMenuItem(title: "Play Sound", action: #selector(toggleSound), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")

    /// Bundled RevTech clip shown until the user picks a video (or removes the wallpaper).
    private static let defaultVideo = Bundle.main.url(forResource: "revtech-r-hold", withExtension: "mp4")

    private var videoURL: URL? {
        get {
            let d = UserDefaults.standard
            if let data = d.data(forKey: "videoBookmark") {
                var stale = false
                if let url = try? URL(resolvingBookmarkData: data, options: [.withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale) {
                    return url
                }
            }
            return d.bool(forKey: "wallpaperRemoved") ? nil : Self.defaultVideo
        }
        set {
            let d = UserDefaults.standard
            if let newValue, let data = try? newValue.bookmarkData() {
                d.set(data, forKey: "videoBookmark")
                d.set(false, forKey: "wallpaperRemoved")
            } else {
                d.removeObject(forKey: "videoBookmark")
                d.set(true, forKey: "wallpaperRemoved")
            }
        }
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "play.rectangle.fill", accessibilityDescription: "LiveWall")

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open LiveWall", action: #selector(openControl), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Change Wallpaper…", action: #selector(changeWallpaper), keyEquivalent: "o"))
        menu.addItem(pauseItem)
        menu.addItem(NSMenuItem(title: "Remove Wallpaper", action: #selector(removeWallpaper), keyEquivalent: ""))
        menu.addItem(soundItem)
        menu.addItem(.separator())
        menu.addItem(loginItem)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit LiveWall", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.items.forEach { $0.target = self }
        menu.addItem(quit)
        statusItem.menu = menu
        updateLoginItem()
        soundItem.state = Audio.on ? .on : .off

        NotificationCenter.default.addObserver(self, selector: #selector(rebuild),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(sleepPause), name: NSWorkspace.screensDidSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(wakeResume), name: NSWorkspace.screensDidWakeNotification, object: nil)

        control.onSet = { [weak self] url in self?.apply(url) }
        control.onStartPause = { [weak self] in self?.togglePause() }
        control.onAudioChange = { [weak self] in self?.applyAudio() }
        control.preview(videoURL)
        rebuild()
        control.show()
    }

    // Clicking the Dock icon reopens the control window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        control.show()
        return true
    }
    // Closing the control window keeps the wallpaper running.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    @objc func openControl() { control.show() }

    @objc func rebuild() {
        walls.forEach { $0.stop() }
        walls = videoURL == nil ? [] : NSScreen.screens.map { WallpaperWindow(screen: $0, url: videoURL, audible: $0 == NSScreen.screens.first) }
        if paused { walls.forEach { $0.player?.pause() } }
    }

    private func apply(_ url: URL) {
        videoURL = url
        paused = false
        syncPauseTitles()
        rebuild()
    }

    private func syncPauseTitles() {
        pauseItem.title = paused ? "Resume" : "Pause"
        control.startPauseButton.title = paused ? "Start" : "Pause"
    }

    @objc func changeWallpaper() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.title = "Choose a video wallpaper"
        panel.prompt = "Set Wallpaper"
        panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie]
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if panel.runModal() == .OK, let url = panel.url {
            control.preview(url)
            apply(url)
        }
    }

    @objc func removeWallpaper() { videoURL = nil; rebuild() }

    @objc func togglePause() {
        paused.toggle()
        syncPauseTitles()
        walls.forEach { paused ? $0.player?.pause() : $0.player?.play() }
    }
    @objc func toggleSound() { Audio.on.toggle(); control.syncAudio(); applyAudio() }
    private func applyAudio() {
        soundItem.state = Audio.on ? .on : .off
        walls.forEach { $0.applyAudio() }
    }
    @objc func sleepPause() { walls.forEach { $0.player?.pause() } }
    @objc func wakeResume() { if !paused { walls.forEach { $0.player?.play() } } }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { NSSound.beep() }
        updateLoginItem()
    }
    private func updateLoginItem() { loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()

// trigger security review
