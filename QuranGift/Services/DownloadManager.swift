import Foundation
import Observation
import UIKit

/// تحميل تلاوات السور على الآيفون للاستماع بدون إنترنت
@MainActor
@Observable
final class DownloadManager {
    static let shared = DownloadManager()

    private(set) var saved: Set<Int> = []
    private(set) var progress: [Int: Double] = [:]
    private(set) var failed: Set<Int> = []
    private(set) var queue: [Int] = []

    @ObservationIgnored private var tasks: [Int: URLSessionDownloadTask] = [:]
    @ObservationIgnored private var observations: [Int: NSKeyValueObservation] = [:]
    @ObservationIgnored private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private let maxConcurrent = 2

    private init() {
        scanSaved()
    }

    // MARK: - الملفات

    /// لكل قارئ مجلد خاص بتلاواته
    nonisolated static func directory(for reciter: Reciter) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base
            .appendingPathComponent("Recitations", isDirectory: true)
            .appendingPathComponent(reciter.folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    nonisolated static func fileURL(for surah: Int, reciter: Reciter) -> URL {
        directory(for: reciter).appendingPathComponent(String(format: "%03d.mp3", surah))
    }

    private var reciter: Reciter { ReciterStore.shared.selected }

    /// عدد سور القارئ الحالي (بعض القرّاء لم يسجّلوا المصحف كاملًا)
    var totalCount: Int { reciter.surahs.count }

    func localURL(for surah: Int) -> URL? {
        let url = Self.fileURL(for: surah, reciter: reciter)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// عند تغيير القارئ: أوقف التحميل الجاري واعرض محفوظات القارئ الجديد
    func reciterChanged() {
        cancelAll()
        failed.removeAll()
        scanSaved()
    }

    private func scanSaved() {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: Self.directory(for: reciter).path)) ?? []
        saved = Set(files.compactMap { name in
            name.hasSuffix(".mp3") ? Int(name.replacingOccurrences(of: ".mp3", with: "")) : nil
        })
    }

    var isDownloading: Bool { !tasks.isEmpty || !queue.isEmpty }
    var savedCount: Int { saved.count }

    func isSaved(_ surah: Int) -> Bool { saved.contains(surah) }

    // MARK: - التحميل

    func download(_ surah: Int) {
        guard reciter.has(surah), !saved.contains(surah), tasks[surah] == nil else { return }
        if tasks.count >= maxConcurrent {
            if !queue.contains(surah) { queue.append(surah) }
            return
        }
        start(surah)
    }

    func downloadAll() {
        for s in reciter.surahs where !saved.contains(s) && tasks[s] == nil && !queue.contains(s) {
            queue.append(s)
        }
        failed.removeAll()
        startNext()
    }

    func cancelAll() {
        queue.removeAll()
        for (s, task) in tasks {
            task.cancel()
            progress[s] = nil
        }
        tasks.removeAll()
        observations.removeAll()
        endBackgroundTaskIfIdle()
    }

    func delete(_ surah: Int) {
        try? FileManager.default.removeItem(at: Self.fileURL(for: surah, reciter: reciter))
        saved.remove(surah)
    }

    private func start(_ surah: Int) {
        beginBackgroundTaskIfNeeded()
        failed.remove(surah)
        progress[surah] = 0

        let reciter = self.reciter
        let dest = Self.fileURL(for: surah, reciter: reciter)
        let task = URLSession.shared.downloadTask(with: reciter.remoteURL(for: surah)) { tempURL, response, error in
            // يعمل على خيط خلفي: انقل الملف فورًا قبل أن يحذفه النظام
            var ok = false
            if let tempURL, error == nil, (response as? HTTPURLResponse)?.statusCode == 200 {
                try? FileManager.default.removeItem(at: dest)
                do {
                    try FileManager.default.moveItem(at: tempURL, to: dest)
                    var url = dest
                    var values = URLResourceValues()
                    values.isExcludedFromBackup = true
                    try? url.setResourceValues(values)
                    ok = true
                } catch {
                    ok = false
                }
            }
            let cancelled = (error as? URLError)?.code == .cancelled
            Task { @MainActor in DownloadManager.shared.finish(surah, ok: ok, cancelled: cancelled) }
        }

        observations[surah] = task.progress.observe(\.fractionCompleted) { p, _ in
            let value = p.fractionCompleted
            Task { @MainActor in DownloadManager.shared.updateProgress(surah, value) }
        }
        tasks[surah] = task
        task.resume()
    }

    private func updateProgress(_ surah: Int, _ value: Double) {
        guard tasks[surah] != nil else { return }
        progress[surah] = value
    }

    private func finish(_ surah: Int, ok: Bool, cancelled: Bool) {
        // تحميل أُلغي (مثلًا عند تغيير القارئ): لا تحسبه
        guard tasks[surah] != nil else { return }
        tasks[surah] = nil
        observations[surah] = nil
        progress[surah] = nil
        if ok {
            saved.insert(surah)
        } else if !cancelled {
            failed.insert(surah)
        }
        startNext()
    }

    private func startNext() {
        while tasks.count < maxConcurrent, !queue.isEmpty {
            let next = queue.removeFirst()
            if !saved.contains(next) { start(next) }
        }
        endBackgroundTaskIfIdle()
    }

    // يسمح بإكمال التحميل لفترة قصيرة إذا خرج المستخدم من التطبيق
    private func beginBackgroundTaskIfNeeded() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "recitations") {
            Task { @MainActor in DownloadManager.shared.endBackgroundTask() }
        }
    }

    private func endBackgroundTaskIfIdle() {
        if tasks.isEmpty && queue.isEmpty { endBackgroundTask() }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}
