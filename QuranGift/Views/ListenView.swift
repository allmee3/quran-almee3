import SwiftUI

/// مشغّل التلاوة بصوت القارئ الذي يختاره المستخدم
struct ListenView: View {
    @Environment(AudioManager.self) private var audio
    @Environment(DownloadManager.self) private var downloads
    @Environment(ReciterStore.self) private var reciters
    @State private var showPicker = false

    @State private var scrubbing = false
    @State private var scrubValue: Double = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    cover
                    changeReciterButton
                    titleRow
                    progressBar
                    controls
                    if let message = audio.errorMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                    lockNote
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
            }
            .background(Theme.ivory)
            .navigationTitle("الاستماع")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showPicker) { ReciterPickerView() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SurahAudioListView()
                    } label: {
                        Image(systemName: "list.bullet")
                    }
                    .accessibilityLabel("قائمة السور والتحميل")
                }
            }
        }
    }

    private var cover: some View {
        VStack(spacing: 14) {
            EightPointStar(color: Theme.goldLight, lineWidth: 3, showCircle: false)
                .frame(width: 56, height: 56)
            Text(reciters.selected.name)
                .font(Theme.quran(34, bold: true))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(reciters.selected.riwaya)
                .font(.footnote)
                .foregroundStyle(Theme.navyMist)
        }
        .padding(.horizontal, 20)
        .frame(width: 280, height: 280)
        .background {
            ZStack {
                Theme.navy
                EightPointStar(color: .white.opacity(0.1), lineWidth: 1)
                    .frame(width: 420, height: 420)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var changeReciterButton: some View {
        Button {
            showPicker = true
        } label: {
            Label("تغيير القارئ", systemImage: "person.2")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.navy)
                .padding(.horizontal, 18)
                .frame(height: 40)
                .background(Theme.navySoft, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var titleRow: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text("سورة \(SurahNames.name(audio.currentSurah))")
                    .font(Theme.quran(30, bold: true))
                    .foregroundStyle(Theme.ink)
                Text("السورة \(audio.currentSurah.arabic) من ١١٤")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            downloadBadge
        }
    }

    @ViewBuilder
    private var downloadBadge: some View {
        let s = audio.currentSurah
        if downloads.isSaved(s) {
            Label("محفوظة على الجهاز", systemImage: "checkmark")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.navy)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(Theme.navySoft, in: Capsule())
        } else if let p = downloads.progress[s] {
            HStack(spacing: 6) {
                ProgressView(value: p).frame(width: 60)
                Text("\(Int(p * 100).arabic)٪").font(.caption)
            }
            .foregroundStyle(Theme.navy)
        } else {
            // الاختيار: هذه السورة فقط، أو القرآن كاملًا بصوت القارئ الحالي
            Menu {
                Button {
                    downloads.download(s)
                } label: {
                    Label("هذه السورة: \(SurahNames.name(s))", systemImage: "arrow.down.circle")
                }
                Button {
                    downloads.downloadAll()
                } label: {
                    Label("القرآن كاملًا (\(downloads.totalCount.arabic) سورة)", systemImage: "arrow.down.circle.fill")
                }
            } label: {
                Label("تحميل", systemImage: "arrow.down.circle")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(Theme.card, in: Capsule())
                    .overlay(Capsule().stroke(Theme.line))
            }
            .foregroundStyle(Theme.navy)
        }
    }

    private var progressBar: some View {
        VStack(spacing: 6) {
            Slider(
                value: Binding(
                    get: { scrubbing ? scrubValue : audio.currentTime },
                    set: { scrubValue = $0 }
                ),
                in: 0...max(audio.duration, 1),
                onEditingChanged: { editing in
                    if editing {
                        scrubValue = audio.currentTime
                    } else {
                        audio.seek(to: scrubValue)
                    }
                    scrubbing = editing
                }
            )
            .disabled(audio.duration <= 0)

            HStack {
                Text(ArabicNumber.time(scrubbing ? scrubValue : audio.currentTime))
                Spacer()
                if audio.isLoading {
                    ProgressView().controlSize(.small)
                }
                Spacer()
                Text(ArabicNumber.time(audio.duration))
            }
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(Theme.muted)
        }
    }

    private var controls: some View {
        HStack {
            Button {
                audio.repeatSurah.toggle()
            } label: {
                Image(systemName: audio.repeatSurah ? "repeat.1" : "repeat")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .background(audio.repeatSurah ? Theme.sand : .clear, in: Circle())
            }
            .foregroundStyle(Theme.goldDark)
            .accessibilityLabel(audio.repeatSurah ? "إيقاف تكرار السورة" : "تكرار السورة")

            Spacer()

            Button { audio.previous() } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
                    .flipsForRightToLeftLayoutDirection(true)
                    .frame(width: 52, height: 52)
            }
            .foregroundStyle(Theme.ink)
            .accessibilityLabel("السورة السابقة")

            Spacer()

            Button { audio.togglePlayPause() } label: {
                Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.white)
                    .frame(width: 76, height: 76)
                    .background(Theme.navyFill, in: Circle())
            }
            .accessibilityLabel(audio.isPlaying ? "إيقاف مؤقت" : "تشغيل")

            Spacer()

            Button { audio.next() } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
                    .flipsForRightToLeftLayoutDirection(true)
                    .frame(width: 52, height: 52)
            }
            .foregroundStyle(Theme.ink)
            .accessibilityLabel("السورة التالية")

            Spacer()

            Menu {
                Button("١٥ دقيقة") { audio.setSleepTimer(minutes: 15) }
                Button("٣٠ دقيقة") { audio.setSleepTimer(minutes: 30) }
                Button("٤٥ دقيقة") { audio.setSleepTimer(minutes: 45) }
                Button("ساعة") { audio.setSleepTimer(minutes: 60) }
                if audio.sleepEndsAt != nil {
                    Button("إلغاء المؤقت", role: .destructive) { audio.setSleepTimer(minutes: nil) }
                }
            } label: {
                Image(systemName: audio.sleepEndsAt == nil ? "timer" : "timer.circle.fill")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
            .foregroundStyle(Theme.goldDark)
            .accessibilityLabel("مؤقت الإيقاف")
        }
    }

    private var lockNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Image(systemName: "lock")
                    .foregroundStyle(Theme.goldDark)
                Text("يستمر التشغيل عند قفل الشاشة، والتحكم من شاشة القفل")
                    .font(.footnote)
                    .foregroundStyle(Theme.goldText)
            }
            if let end = audio.sleepEndsAt {
                Text("سيتوقف التشغيل الساعة \(end.formatted(date: .omitted, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(Theme.goldText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Theme.sand, in: RoundedRectangle(cornerRadius: 16))
    }
}

/// قائمة السور مع تحميل التلاوات للاستماع بدون إنترنت
struct SurahAudioListView: View {
    @Environment(AudioManager.self) private var audio
    @Environment(DownloadManager.self) private var downloads

    var body: some View {
        List {
            Section {
                summaryCard
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 12, trailing: 16))
                    .listRowBackground(Theme.ivory)
                    .listRowSeparator(.hidden)
            }

            Section {
                ForEach(1...114, id: \.self) { n in
                    row(n)
                        .listRowBackground(Theme.ivory)
                        .swipeActions(edge: .trailing) {
                            if downloads.isSaved(n) {
                                Button(role: .destructive) { downloads.delete(n) } label: {
                                    Label("حذف", systemImage: "trash")
                                }
                            }
                        }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.ivory)
        .navigationTitle("تلاوات \(ReciterStore.shared.selected.name)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summaryCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text("المحفوظ على الجهاز")
                Spacer()
                Text("\(downloads.savedCount.arabic) من \(downloads.totalCount.arabic) سورة")
            }
            .font(.footnote)
            .foregroundStyle(Theme.navyMist)

            ProgressView(value: Double(downloads.savedCount), total: Double(max(downloads.totalCount, 1)))
                .tint(Theme.goldLight)

            Button {
                if downloads.isDownloading { downloads.cancelAll() } else { downloads.downloadAll() }
            } label: {
                Text(downloads.isDownloading ? "إيقاف التحميل" : (downloads.savedCount >= downloads.totalCount ? "جميع التلاوات محفوظة" : "تحميل المصحف كاملًا للاستماع بدون إنترنت"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.navy)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .disabled(downloads.savedCount >= downloads.totalCount && !downloads.isDownloading)

            if downloads.isDownloading {
                Text("أبقِ التطبيق مفتوحًا حتى يكتمل التحميل")
                    .font(.caption)
                    .foregroundStyle(Theme.navyMist)
            }
        }
        .padding(16)
        .background(Theme.navyFill, in: RoundedRectangle(cornerRadius: 20))
    }

    private func row(_ n: Int) -> some View {
        let saved = downloads.isSaved(n)
        let isCurrent = audio.currentSurah == n
        return HStack(spacing: 14) {
            Text(n.arabic)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.goldText)
                .frame(width: 38, height: 38)
                .background(Theme.sand, in: RoundedRectangle(cornerRadius: 12))

            Button {
                audio.play(surah: n)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(SurahNames.name(n))
                            .font(Theme.quran(20, bold: true))
                            .foregroundStyle(Theme.ink)
                        if isCurrent && audio.isPlaying {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.caption)
                                .foregroundStyle(Theme.navy)
                        }
                    }
                    Text(status(n, saved: saved))
                        .font(.caption)
                        .foregroundStyle(downloads.failed.contains(n) ? .red : Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            downloadControl(n, saved: saved)
        }
        .padding(.vertical, 4)
    }

    private func status(_ n: Int, saved: Bool) -> String {
        if !ReciterStore.shared.selected.has(n) { return "غير متوفرة بصوت هذا القارئ" }
        if saved { return "محفوظة · تعمل بدون إنترنت" }
        if let p = downloads.progress[n] { return "جارٍ التحميل \(Int(p * 100).arabic)٪" }
        if downloads.failed.contains(n) { return "تعذّر التحميل، حاول مرة أخرى" }
        if downloads.queue.contains(n) { return "في الانتظار" }
        return "غير محمّلة"
    }

    @ViewBuilder
    private func downloadControl(_ n: Int, saved: Bool) -> some View {
        if !ReciterStore.shared.selected.has(n) {
            Color.clear.frame(width: 44, height: 44)
        } else if saved {
            Image(systemName: "checkmark")
                .font(.body.weight(.bold))
                .foregroundStyle(Theme.navy)
                .frame(width: 44, height: 44)
                .background(Theme.navySoft, in: Circle())
                .accessibilityLabel("محفوظة")
        } else if let p = downloads.progress[n] {
            ZStack {
                Circle().stroke(Theme.line, lineWidth: 3)
                Circle().trim(from: 0, to: CGFloat(p))
                    .stroke(Theme.navy, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 30, height: 30)
            .frame(width: 44, height: 44)
            .accessibilityLabel("جارٍ التحميل")
        } else {
            Button {
                downloads.download(n)
            } label: {
                Image(systemName: "arrow.down")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(Theme.card, in: Circle())
                    .overlay(Circle().stroke(Theme.frameInner))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.navy)
            .accessibilityLabel("تحميل سورة \(SurahNames.name(n))")
        }
    }
}
