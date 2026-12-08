import AVFoundation
import MediaPlayer
import Observation
import UIKit

/// مشغّل التلاوة: يستمر عند قفل الشاشة، ويظهر في شاشة القفل ومركز التحكم
@MainActor
@Observable
final class AudioManager {
    static let shared = AudioManager()

    private(set) var currentSurah: Int
    private(set) var isPlaying = false
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    var repeatSurah = false
    private(set) var sleepEndsAt: Date?

    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var sleepTask: Task<Void, Never>?
    @ObservationIgnored private var hasItem = false

    private init() {
        let saved = UserDefaults.standard.integer(forKey: Keys.lastPlayedSurah)
        currentSurah = (1...114).contains(saved) ? saved : 1
        configureSession()
        configureRemoteCommands()
        observeInterruptions()
    }

    // MARK: - التشغيل

    private var reciter: Reciter { ReciterStore.shared.selected }

    func play(surah: Int) {
        guard (1...114).contains(surah) else { return }
        currentSurah = surah
        guard reciter.has(surah) else {
            stopPlayback()
            errorMessage = "سورة \(SurahNames.name(surah)) غير متوفرة بصوت \(reciter.name). اختر قارئًا آخر."
            return
        }
        UserDefaults.standard.set(surah, forKey: Keys.lastPlayedSurah)
        errorMessage = nil
        currentTime = 0
        duration = 0
        isLoading = true

        let url = DownloadManager.shared.localURL(for: surah) ?? reciter.remoteURL(for: surah)
        let item = AVPlayerItem(url: url)

        if player == nil {
            let p = AVPlayer()
            p.automaticallyWaitsToMinimizeStalling = true
            player = p
            addTimeObserver(to: p)
        }

        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { _ in
            Task { @MainActor in AudioManager.shared.handleItemEnded() }
        }

        statusObservation = item.observe(\.status) { item, _ in
            let ready = item.status == .readyToPlay
            let failed = item.status == .failed
            let seconds = item.duration.seconds
            Task { @MainActor in
                AudioManager.shared.handleStatus(ready: ready, failed: failed, seconds: seconds)
            }
        }

        try? AVAudioSession.sharedInstance().setActive(true)
        player?.replaceCurrentItem(with: item)
        hasItem = true
        player?.play()
        isPlaying = true
        updateNowPlaying()
    }

    func togglePlayPause() {
        isPlaying ? pause() : resume()
    }

    func resume() {
        guard hasItem, let player else { play(surah: currentSurah); return }
        try? AVAudioSession.sharedInstance().setActive(true)
        player.play()
        isPlaying = true
        updateNowPlaying()
    }

    func pause() {
        player?.pause()
        isPlaying = false
        updateNowPlaying()
    }

    /// التالي والسابق يتخطيان السور غير المتوفرة عند القارئ الحالي
    func next() { play(surah: neighbour(of: currentSurah, step: 1)) }

    func previous() {
        if currentTime > 5 { seek(to: 0) } else { play(surah: neighbour(of: currentSurah, step: -1)) }
    }

    private func neighbour(of surah: Int, step: Int) -> Int {
        var s = surah
        for _ in 0..<114 {
            s += step
            if s > 114 { s = 1 }
            if s < 1 { s = 114 }
            if reciter.has(s) { return s }
        }
        return surah
    }

    /// عند تغيير القارئ: أعد تشغيل السورة نفسها بصوته إن كانت تعمل، وإلا أوقف
    func reciterChanged() {
        let wasPlaying = isPlaying
        stopPlayback()
        errorMessage = nil
        if wasPlaying { play(surah: currentSurah) } else { updateNowPlaying() }
    }

    private func stopPlayback() {
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        statusObservation = nil
        hasItem = false
        isPlaying = false
        isLoading = false
        currentTime = 0
        duration = 0
        updateNowPlaying()
    }

    func seek(to seconds: Double) {
        let target = max(0, min(seconds, duration > 0 ? duration : seconds))
        player?.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        currentTime = target
        updateNowPlaying()
    }

    private func handleStatus(ready: Bool, failed: Bool, seconds: Double) {
        if ready {
            isLoading = false
            if seconds.isFinite { duration = seconds }
            updateNowPlaying()
        } else if failed {
            isLoading = false
            isPlaying = false
            errorMessage = "تعذّر تشغيل التلاوة. تأكد من الاتصال بالإنترنت أو حمّل السورة."
        }
    }

    private func handleItemEnded() {
        if repeatSurah {
            seek(to: 0)
            player?.play()
            isPlaying = true
        } else {
            next()
        }
    }

    // MARK: - مؤقت الإيقاف

    func setSleepTimer(minutes: Int?) {
        sleepTask?.cancel()
        guard let minutes else { sleepEndsAt = nil; return }
        let end = Date().addingTimeInterval(TimeInterval(minutes * 60))
        sleepEndsAt = end
        sleepTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(minutes * 60))
            guard !Task.isCancelled else { return }
            AudioManager.shared.pause()
            AudioManager.shared.sleepEndsAt = nil
        }
    }

    // MARK: - الجلسة الصوتية (التشغيل في الخلفية)

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [])
    }

    private func observeInterruptions() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { note in
            let info = note.userInfo
            let typeValue = info?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsValue = info?[AVAudioSessionInterruptionOptionKey] as? UInt
            Task { @MainActor in
                AudioManager.shared.handleInterruption(typeValue: typeValue, optionsValue: optionsValue)
            }
        }
    }

    private func handleInterruption(typeValue: UInt?, optionsValue: UInt?) {
        guard let typeValue, let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
        if type == .began {
            isPlaying = false
            updateNowPlaying()
        } else if let optionsValue,
                  AVAudioSession.InterruptionOptions(rawValue: optionsValue).contains(.shouldResume) {
            resume()
        }
    }

    private func addTimeObserver(to player: AVPlayer) {
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
        ) { time in
            let seconds = time.seconds
            Task { @MainActor in AudioManager.shared.handleTick(seconds) }
        }
    }

    private func handleTick(_ seconds: Double) {
        if seconds.isFinite { currentTime = seconds }
        if duration == 0, let d = player?.currentItem?.duration.seconds, d.isFinite, d > 0 {
            duration = d
            updateNowPlaying()
        }
    }

    // MARK: - شاشة القفل ومركز التحكم

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { _ in
            Task { @MainActor in AudioManager.shared.resume() }
            return .success
        }
        center.pauseCommand.addTarget { _ in
            Task { @MainActor in AudioManager.shared.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { _ in
            Task { @MainActor in AudioManager.shared.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.addTarget { _ in
            Task { @MainActor in AudioManager.shared.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { _ in
            Task { @MainActor in AudioManager.shared.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { event in
            guard let e = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let position = e.positionTime
            Task { @MainActor in AudioManager.shared.seek(to: position) }
            return .success
        }
    }

    @ObservationIgnored private var artworkCache: (name: String, art: MPMediaItemArtwork)?

    private func artwork(for name: String) -> MPMediaItemArtwork {
        if let artworkCache, artworkCache.name == name { return artworkCache.art }
        let art = Self.makeArtwork(name)
        artworkCache = (name, art)
        return art
    }

    // خارج MainActor: النظام يطلب الصورة من خيط خلفي
    private nonisolated static func makeArtwork(_ name: String) -> MPMediaItemArtwork {
        let size = CGSize(width: 600, height: 600)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(red: 0x1F / 255, green: 0x3A / 255, blue: 0x5F / 255, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            let font = UIFont(name: "Amiri-Bold", size: 64) ?? UIFont.boldSystemFont(ofSize: 58)
            let title = NSAttributedString(string: name, attributes: [
                .font: font, .foregroundColor: UIColor.white, .paragraphStyle: style
            ])
            let sub = NSAttributedString(string: "القرآن الكريم", attributes: [
                .font: UIFont.systemFont(ofSize: 40, weight: .medium),
                .foregroundColor: UIColor(red: 0xC9 / 255, green: 0xA4 / 255, blue: 0x5C / 255, alpha: 1),
                .paragraphStyle: style
            ])
            title.draw(in: CGRect(x: 30, y: 170, width: size.width - 60, height: 180))
            sub.draw(in: CGRect(x: 0, y: 360, width: size.width, height: 60))
        }
        return MPMediaItemArtwork(boundsSize: size) { _ in image }
    }

    private func updateNowPlaying() {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: "سورة \(SurahNames.name(currentSurah))",
            MPMediaItemPropertyArtist: reciter.name,
            MPMediaItemPropertyAlbumTitle: "القرآن الكريم",
            MPMediaItemPropertyArtwork: artwork(for: reciter.name),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
