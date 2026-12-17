import Foundation
import Combine
import CoreText
import QuartzCore
import AetherEngine

/// Bridges AetherEngine's raw ASS events to libass (`LibassSubtitleRenderer`).
///
/// AetherEngine supplies the per-track ASS header (`TrackInfo.assHeader`, or
/// `sidecarASSHeader` for an external subtitle) and emits event lines when
/// `LoadOptions.preserveASSMarkup` is enabled.  The coordinator keeps the
/// renderer lifecycle on the main actor while writing embedded fonts off-main.
///
/// A renderer gets the whole script once; lines that arrive later are added to its track
/// (`appendNewEvents`), so the line on screen is never reloaded away.
struct ASSRenderSnapshot {
    let offset: TimeInterval
    let image: ASSFrameImage?
    let dialogueIdentity: [String]
    let rendererGeneration: Int
    let rendererID: ObjectIdentifier
}

@MainActor
final class ASSRenderCoordinator {
    enum ReloadEvent {
        case began
        case frameRendered(ASSRenderSnapshot)
        case finished(ASSRenderSnapshot)
    }

    private(set) var renderer: LibassSubtitleRenderer?
    let reloadSignal = PassthroughSubject<ReloadEvent, Never>()
    var onRendererChanged: ((LibassSubtitleRenderer?) -> Void)?

    private let player: AetherEngine
    private let channel: SubtitleChannel
    private var builder: ASSScriptBuilder?
    private var cancellables = Set<AnyCancellable>()
    private var generation = 0
    private var offered = Set<OfferKey>()
    /// New cues are waiting to reach the renderer.
    private var pendingReload = false
    /// The renderer on screen has had its whole script; later cues are appended.
    private var hasLoadedInitialTrack = false
    /// The script's events in the order they came (`builder` holds the same ones), with the
    /// times libass sees. Only added to, so a new cue costs the same however long the track is.
    private var events: [(start: Double, end: Double, identity: String)] = []
    /// How many of `events` the renderer on screen has.
    private var loadedEventCount = 0
    private var lastSourceTime = 0.0
    private var lastSourceTimeWallClock = CACurrentMediaTime()
    /// Whether the clock moved at its last report. AetherEngine's software route reports every
    /// 0.25 s, also while the picture waits for audio after a skip (the same time at each report),
    /// so a frame counts on from the last report only while the clock runs. Counting on from a
    /// standing clock ran the time ahead and back at every report: a line starting or ending in
    /// that quarter second blinked, once or several times.
    private var clockIsRunning = false
    /// The time the display link last drew. Between skips it never goes back: a report a little
    /// behind the counted-on time holds the subtitles for a moment instead of stepping them back.
    private var lastDrawnOffset: TimeInterval?
    private var subtitleDelaySeconds = 0.0
    private var displayLink: CADisplayLink?
    private var isRendering = false
    private var pendingRender: (offset: TimeInterval, reloadRevision: Int?, isRequiredReloadRender: Bool)?
    private var reloadRevision = 0
    private var reloadInFlightRevision: Int?
    private var requiredReloadPasses = 0
    private var lastSnapshotDialogueIdentity: [String]?
    private var lastSnapshotIdentityValidity: Range<Double>?
    private var lastSnapshotRendererGeneration: Int?
    private var lastSnapshotRendererID: ObjectIdentifier?
    private var installedFontKeys = Set<String>()
    private var dialogueFontScale: Double?
    /// A renderer with newly arrived fonts, made while the one on screen keeps drawing.
    /// AetherEngine reads an MKV's fonts after the first frame, so they come while subtitles
    /// already show; swapping renderers at once blanked the line on screen. The new one takes
    /// over once it has drawn a frame, between two lines (`swapPreparedRendererIfDue`).
    private var preparedRenderer: LibassSubtitleRenderer?
    private var preparedReadyAt: CFTimeInterval?
    /// The longest wait for a gap between lines before the prepared renderer takes over anyway.
    static let swapGapWait: CFTimeInterval = 8
    private var lastCanvas: (size: CGSize, scale: CGFloat)?
    /// The last skip (a jump of the clock). For a moment after it, a frame asked for a time on
    /// the skip's other side (the picture not there yet) draws the skip's target instead.
    private var lastJump: (from: Double, to: Double, at: CFTimeInterval)?
    static let jumpSettleSeconds: CFTimeInterval = 1.5
    // Test builds: notes for SubtitleTimingLog.
    private var notedJumpGuard = false
    private var reloadsSinceJump = 0
    private var addedLinesSinceJump = 0
    private var rendererMadeAt: CFTimeInterval?
    private var afterSkipLineNotes = 0
    private var afterSkipIdentity: [String]?
    private var notedClockRuns = false
    private var heldFrames = 0
    private var largestHeldStep = 0.0
    private var holdWindowStart = CACurrentMediaTime()

    private struct OfferKey: Hashable {
        let id: Int
        let endTime: Double
    }

    init(player: AetherEngine, channel: SubtitleChannel = .primary) {
        self.player = player
        self.channel = channel
    }

    func setSubtitleDelay(_ seconds: Double) {
        subtitleDelaySeconds = seconds
        lastDrawnOffset = nil
        let target = currentPlaybackTime() - seconds
        requestRender(at: target)
    }

    func canvasDidChange(for changedRenderer: LibassSubtitleRenderer, size: CGSize, scale: CGFloat) {
        lastCanvas = (size, scale)
        guard let renderer, renderer === changedRenderer else { return }
        let revision: Int
        if let inFlight = reloadInFlightRevision {
            revision = inFlight
        } else {
            reloadRevision &+= 1
            revision = reloadRevision
            reloadInFlightRevision = revision
            reloadSignal.send(.began)
        }
        // If a frame was already queued before setCanvasSize's work, it may consume
        // one pass before the stale zero-offset frame is enqueued behind that work.
        requiredReloadPasses = max(requiredReloadPasses, isRendering ? 3 : 2)
        requestRender(
            at: currentPlaybackTime() - subtitleDelaySeconds,
            reloadRevision: revision,
            isRequiredReloadRender: true
        )
    }

    /// Pass `TrackInfo.assHeader` for an embedded track or `sidecarASSHeader`
    /// for a sidecar track. A missing header leaves the text overlay path active.
    func activate(header: String?, itemID: String, dialogueFontScale: Double? = nil) {
        deactivate()
        guard let header, !header.isEmpty else { return }

        generation += 1
        let currentGeneration = generation
        let fontsDirectory = Self.fontsDirectory(itemID: itemID)
        self.dialogueFontScale = dialogueFontScale
        if channel == .primary {
            SubtitleTimingLog.begin("ASS subtitles on (libass): \(player.fontAttachments.count) MKV fonts known, attachments \(player.attachmentReadState)")
        }
        builder = ASSScriptBuilder(header: header)
        installedFontKeys.removeAll(keepingCapacity: false)

        applyFontAttachments(player.fontAttachments, in: fontsDirectory, generation: currentGeneration)

        player.$fontAttachments
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] fonts in
                guard let self, self.generation == currentGeneration, !fonts.isEmpty else { return }
                self.applyFontAttachments(fonts, in: fontsDirectory, generation: currentGeneration)
            }
            .store(in: &cancellables)

        (channel == .primary ? player.$subtitleCues : player.$secondarySubtitleCues)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] cues in self?.consume(cues) }
            .store(in: &cancellables)

        player.clock.$sourceTime
            .receive(on: DispatchQueue.main)
            .sink { [weak self] sourceTime in
                guard let self else { return }
                let jumped = abs(sourceTime - self.lastSourceTime) > 1.0
                if jumped {
                    self.noteJump(from: self.lastSourceTime, to: sourceTime)
                    self.dropStalePendingRender(at: sourceTime - self.subtitleDelaySeconds)
                }
                let wasRunning = self.clockIsRunning
                self.clockIsRunning = !jumped && sourceTime > self.lastSourceTime
                self.noteClockAfterSkip(wasRunning: wasRunning)
                self.lastSourceTime = sourceTime
                self.lastSourceTimeWallClock = CACurrentMediaTime()
                self.flushIfDue()
                self.swapPreparedRendererIfDue()
                // When paused or seeking, CADisplayLink is inactive, so clock ticks update the frame
                if self.player.state != .playing {
                    self.requestRender(at: sourceTime - self.subtitleDelaySeconds)
                }
            }
            .store(in: &cancellables)

        player.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self else { return }
                self.lastDrawnOffset = nil
                if state == .playing {
                    self.startDisplayLink()
                } else {
                    self.stopDisplayLink()
                    let time = self.currentPlaybackTime() - self.subtitleDelaySeconds
                    self.requestRender(at: time)
                }
            }
            .store(in: &cancellables)
    }

    func deactivate() {
        stopDisplayLink()
        generation += 1
        cancellables.removeAll()
        renderer = nil
        onRendererChanged?(nil)
        builder = nil
        offered.removeAll(keepingCapacity: false)
        pendingReload = false
        hasLoadedInitialTrack = false
        events.removeAll(keepingCapacity: false)
        loadedEventCount = 0
        isRendering = false
        pendingRender = nil
        reloadRevision &+= 1
        reloadInFlightRevision = nil
        requiredReloadPasses = 0
        installedFontKeys.removeAll(keepingCapacity: false)
        dialogueFontScale = nil
        preparedRenderer = nil
        preparedReadyAt = nil
        lastJump = nil
        clockIsRunning = false
        lastDrawnOffset = nil
        rendererMadeAt = nil
        resetSnapshotCache()
    }

    /// Applied to the renderers in place; the next frame is drawn with it.
    func setDialogueFontScale(_ scale: Double?) {
        guard dialogueFontScale != scale else { return }
        dialogueFontScale = scale
        renderer?.setDialogueFontScale(scale)
        preparedRenderer?.setDialogueFontScale(scale)
        requestRender(at: currentPlaybackTime() - subtitleDelaySeconds)
    }

    private func applyFontAttachments(_ fonts: [FontAttachment], in directory: URL, generation currentGeneration: Int) {
        let keys = Set(fonts.map(\.filename))
        if renderer != nil && keys == installedFontKeys { return }
        installedFontKeys = keys

        let present = Self.allFontsPresent(fonts, in: directory)
        if !fonts.isEmpty {
            let megabytes = Double(fonts.reduce(0) { $0 + $1.data.count }) / 1_048_576
            note(String(format: "MKV fonts: %ld, %.1f MB", fonts.count, megabytes)
                 + (present ? " (kept from before)" : " (written now)"))
        }
        if present {
            placeRenderer(at: directory, fonts: fonts, generation: currentGeneration)
            Self.registerFontsAsync(fonts: fonts, in: directory)
        } else {
            Task.detached(priority: .userInitiated) { [weak self] in
                Self.write(fonts, to: directory)
                Self.registerFontsAsync(fonts: fonts, in: directory)
                await self?.placeRendererIfCurrent(currentGeneration, at: directory, fonts: fonts)
            }
        }
    }

    /// The first renderer goes on screen at once. One made later, for fonts that arrived while
    /// subtitles show, is prepared off screen and swapped in between two lines.
    private func placeRenderer(at directory: URL, fonts: [FontAttachment], generation currentGeneration: Int) {
        let made = makeRenderer(at: directory, fonts: fonts)
        if renderer == nil {
            install(made)
        } else {
            prepare(made, generation: currentGeneration)
        }
    }

    private func placeRendererIfCurrent(_ generation: Int, at directory: URL, fonts: [FontAttachment]) {
        guard self.generation == generation else { return }
        placeRenderer(at: directory, fonts: fonts, generation: generation)
    }

    private func makeRenderer(at directory: URL, fonts: [FontAttachment]) -> LibassSubtitleRenderer {
        LibassSubtitleRenderer(
            fontsDirectory: directory,
            fonts: fonts,
            dialogueFontScale: dialogueFontScale,
            diagnosticsPrefix: channel == .primary ? "" : "secondary: "
        )
    }

    /// Loads the subtitles into `prepared` and draws one frame with it, off screen: the fonts and
    /// libass set themselves up there (the slow part, slowest on the first item after launch).
    private func prepare(_ prepared: LibassSubtitleRenderer, generation currentGeneration: Int) {
        preparedRenderer = prepared
        preparedReadyAt = nil
        if let lastCanvas { prepared.setCanvasSize(lastCanvas.size, scale: lastCanvas.scale) }
        if let builder { prepared.loadTrack(content: builder.script()) }
        let started = CACurrentMediaTime()
        prepared.loadFrame(offset: currentPlaybackTime() - subtitleDelaySeconds) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.generation == currentGeneration, self.preparedRenderer === prepared else { return }
                self.preparedReadyAt = CACurrentMediaTime()
                self.note("renderer with the new fonts ready in \(Int((CACurrentMediaTime() - started) * 1000)) ms")
                self.swapPreparedRendererIfDue()
            }
        }
    }

    /// The prepared renderer takes over when no line is on screen, or after `swapGapWait`.
    private func swapPreparedRendererIfDue() {
        guard let prepared = preparedRenderer, let readyAt = preparedReadyAt else { return }
        let time = currentPlaybackTime() - subtitleDelaySeconds
        let inGap = Self.dialogueIdentityState(in: events.prefix(loadedEventCount), at: time).identity.isEmpty
        let waited = CACurrentMediaTime() - readyAt
        guard inGap || waited >= Self.swapGapWait else { return }
        note(inGap ? "renderer with the new fonts took over between lines"
                   : "renderer with the new fonts took over after \(Int(waited)) s without a gap")
        install(prepared)
    }

    private func install(_ renderer: LibassSubtitleRenderer) {
        preparedRenderer = nil
        preparedReadyAt = nil
        rendererMadeAt = CACurrentMediaTime()
        if self.renderer != nil {
            reloadInFlightRevision = nil
            requiredReloadPasses = 0
            isRendering = false
            pendingRender = nil
            resetSnapshotCache()
        }
        // A new renderer gets the whole script once (`flushIfDue`), then later lines appended.
        hasLoadedInitialTrack = false
        loadedEventCount = 0
        if !offered.isEmpty {
            pendingReload = true
        }
        self.renderer = renderer
        onRendererChanged?(renderer)
        let initialTime = currentPlaybackTime() - subtitleDelaySeconds
        requestRender(at: initialTime)
        if player.state == .playing {
            startDisplayLink()
        }
        flushIfDue()
    }

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(handleDisplayLink(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func handleDisplayLink(_ link: CADisplayLink) {
        guard player.state == .playing else { return }
        flushIfDue()
        swapPreparedRendererIfDue()
        let targetTime = currentPlaybackTime(targetTimestamp: link.targetTimestamp)
        var offset = targetTime - subtitleDelaySeconds
        if let last = lastDrawnOffset, offset < last, last - offset < 1.0 {
            heldFrames += 1
            largestHeldStep = max(largestHeldStep, last - offset)
            offset = last
        }
        lastDrawnOffset = offset
        requestRender(at: offset)
    }

    /// Pipeline compensation lead (seconds). Compensates for AVPlayerLayer video presentation lead
    /// over audio currentTime (~100ms) plus asynchronous libass rasterization on the renderer's
    /// queue, image blending, main-thread hop, and CoreAnimation commit (~50ms).
    static let presentationPipelineLeadSeconds: TimeInterval = 0.150

    /// Evaluates the true presentation time of the playing media.
    /// When AVPlayer is playing, reads its exact hardware timebase directly,
    /// eliminating the 50-150ms quantization and queue delay of periodic observer hops.
    private func currentPlaybackTime(targetTimestamp: CFTimeInterval? = nil) -> Double {
        if let avPlayer = player.currentAVPlayer {
            let t = avPlayer.currentTime()
            if t.isValid && !t.isIndefinite && t.seconds.isFinite && t.seconds >= 0 {
                // The playlist shift is piecewise constant across producer seams. Use the
                // shift attached to this item-time position so buffered frames on either side
                // of a seam stay aligned with source-PTS subtitle cues.
                if player.state == .playing {
                    // Compensate for:
                    // 1. Display scanout lead (targetTimestamp is when the prepared frame will physically be scanned out).
                    // 2. Async render pipeline latency (libass queue -> blending -> main hop -> CA commit: ~50ms).
                    // 3. AVPlayerLayer video presentation lead over audio currentTime (~100ms).
                    let rate = Double(avPlayer.rate)
                    let playbackRate = rate.isFinite ? max(0, rate) : 0
                    let vsyncLead = targetTimestamp.map { max(0, min(0.08, $0 - CACurrentMediaTime())) } ?? 0
                    let totalLead = (vsyncLead + Self.presentationPipelineLeadSeconds) * playbackRate
                    let ledItemTime = t.seconds + totalLead
                    return player.presentationAxisMap.sourceSeconds(forItemSeconds: ledItemTime)
                        ?? (ledItemTime + player.playlistShiftSeconds)
                }
                return player.presentationAxisMap.sourceSeconds(forItemSeconds: t.seconds)
                    ?? (t.seconds + player.playlistShiftSeconds)
            }
        }
        let elapsed = CACurrentMediaTime() - lastSourceTimeWallClock
        var base = lastSourceTime + (clockIsRunning && elapsed >= 0 && elapsed < 0.5 ? elapsed : 0)
        if player.state == .playing {
            let vsyncLead = targetTimestamp.map { max(0, min(0.08, $0 - CACurrentMediaTime())) } ?? 0
            base += vsyncLead + Self.presentationPipelineLeadSeconds
        }
        return base
    }

    /// Single-in-flight queue gating:
    /// Never allows more than 1 frame render task on the renderer's queue at a time.
    /// Intermediate frames during heavy rendering are collapsed into `pendingRender`,
    /// completely preventing work queue backlog (which otherwise causes 200-500ms lag).
    private func requestRender(
        at requestedOffset: TimeInterval,
        reloadRevision: Int? = nil,
        isRequiredReloadRender: Bool = false
    ) {
        guard let renderer else { return }
        let offset = settledOffset(requestedOffset)
        if isRendering {
            if let pendingRender {
                self.pendingRender = (
                    offset,
                    reloadRevision ?? pendingRender.reloadRevision,
                    pendingRender.isRequiredReloadRender || isRequiredReloadRender
                )
            } else if isRequiredReloadRender {
                self.pendingRender = (offset, reloadRevision, true)
            } else {
                self.pendingRender = (offset, nil, false)
            }
            return
        }

        isRendering = true
        pendingRender = nil
        let captureGeneration = generation
        let captureRendererID = ObjectIdentifier(renderer)
        let previousSnapshotDialogueIdentity = lastSnapshotDialogueIdentity
        let previousSnapshotIdentityValidity = lastSnapshotIdentityValidity
        let previousSnapshotRendererGeneration = lastSnapshotRendererGeneration
        let previousSnapshotRendererID = lastSnapshotRendererID
        let dialogueTimeline = events.prefix(loadedEventCount)
        renderer.loadFrame(offset: offset) { [weak self] image in
            // `loadFrame` completes on the renderer's serial queue. Keep the
            // exact requested offset beside its image and resolve identities from
            // the loaded script snapshot before another render can be queued.
            let canReuseIdentity = !isRequiredReloadRender
                && previousSnapshotRendererGeneration == captureGeneration
                && previousSnapshotRendererID == captureRendererID
                && previousSnapshotIdentityValidity?.contains(offset) == true
            let identityState = canReuseIdentity
                ? (identity: previousSnapshotDialogueIdentity ?? [],
                   validity: previousSnapshotIdentityValidity ?? (-Double.infinity..<Double.infinity))
                : Self.dialogueIdentityState(in: dialogueTimeline, at: offset)
            let snapshot = ASSRenderSnapshot(
                offset: offset,
                image: image,
                dialogueIdentity: identityState.identity,
                rendererGeneration: captureGeneration,
                rendererID: captureRendererID)
            DispatchQueue.main.async {
                guard let self, self.generation == captureGeneration else { return }
                if let made = self.rendererMadeAt, self.renderer.map({ ObjectIdentifier($0) }) == captureRendererID {
                    self.rendererMadeAt = nil
                    self.note("first frame \(Int((CACurrentMediaTime() - made) * 1000)) ms after its renderer was made")
                }
                if isRequiredReloadRender, let reloadRevision,
                   self.reloadInFlightRevision == reloadRevision {
                    self.requiredReloadPasses = max(0, self.requiredReloadPasses - 1)
                    if self.requiredReloadPasses > 0 {
                        self.pendingRender = (
                            self.currentPlaybackTime() - self.subtitleDelaySeconds,
                            reloadRevision,
                            true
                        )
                    }
                }
                let hasPendingReloadRender = reloadRevision != nil
                    && self.pendingRender?.reloadRevision == reloadRevision
                    && self.pendingRender?.isRequiredReloadRender == true
                if let reloadRevision,
                   self.reloadInFlightRevision == reloadRevision,
                   self.requiredReloadPasses == 0,
                   !hasPendingReloadRender {
                    self.reloadInFlightRevision = nil
                    self.cacheAcceptedSnapshot(snapshot, validity: identityState.validity)
                    self.reloadSignal.send(.finished(snapshot))
                    self.noteLinesAfterSkip(snapshot)
                } else if reloadRevision == nil, self.reloadInFlightRevision == nil,
                          !isRequiredReloadRender {
                    self.cacheAcceptedSnapshot(snapshot, validity: identityState.validity)
                    self.reloadSignal.send(.frameRendered(snapshot))
                    self.noteLinesAfterSkip(snapshot)
                }
                self.isRendering = false
                if let next = self.pendingRender {
                    self.pendingRender = nil
                    self.requestRender(
                        at: next.offset,
                        reloadRevision: next.reloadRevision,
                        isRequiredReloadRender: next.isRequiredReloadRender
                    )
                }
                self.flushIfDue()
            }
        }
    }

    private func cacheAcceptedSnapshot(_ snapshot: ASSRenderSnapshot, validity: Range<Double>) {
        lastSnapshotDialogueIdentity = snapshot.dialogueIdentity
        lastSnapshotIdentityValidity = validity
        lastSnapshotRendererGeneration = snapshot.rendererGeneration
        lastSnapshotRendererID = snapshot.rendererID
    }

    private func resetSnapshotCache() {
        lastSnapshotDialogueIdentity = nil
        lastSnapshotIdentityValidity = nil
        lastSnapshotRendererGeneration = nil
        lastSnapshotRendererID = nil
    }

    nonisolated static func activeDialogueIdentity(
        in timeline: [(start: Double, end: Double, identity: String)],
        at offset: TimeInterval
    ) -> [String] {
        dialogueIdentityState(in: timeline, at: offset).identity
    }

    nonisolated static func dialogueIdentityState<Timeline: Collection>(
        in timeline: Timeline,
        at offset: TimeInterval
    ) -> (identity: [String], validity: Range<Double>)
    where Timeline.Element == (start: Double, end: Double, identity: String) {
        var identity: [String] = []
        var lower = -Double.infinity
        var upper = Double.infinity
        for event in timeline {
            // Even an unchanged composite can cross into a different ASS event.
            // Reuse its identity only until the next start or end boundary.
            if event.start <= offset { lower = max(lower, event.start) } else { upper = min(upper, event.start) }
            if event.end <= offset { lower = max(lower, event.end) } else { upper = min(upper, event.end) }
            if offset >= event.start, offset < event.end {
                identity.append(eventKey(event))
            }
        }
        return (identity, lower..<upper)
    }

    /// `start|end|line`, as the dialogue identities spell an event.
    nonisolated static func eventKey(_ event: (start: Double, end: Double, identity: String)) -> String {
        "\(event.start)|\(event.end)|\(event.identity)"
    }

    private func consume(_ cues: [SubtitleCue]) {
        guard let builder else { return }
        var added = false
        for cue in cues {
            guard case .text(let raw) = cue.body,
                  offered.insert(OfferKey(id: cue.id, endTime: cue.endTime)).inserted else { continue }
            // One line at a time, so the builder says which ones are new.
            for line in raw.split(separator: "\n", omittingEmptySubsequences: true) {
                let rawLine = String(line)
                guard builder.add(rawEventText: rawLine, start: cue.startTime, end: cue.endTime),
                      let event = Self.scriptEvent(rawLine, start: cue.startTime, end: cue.endTime) else { continue }
                events.append(event)
                added = true
            }
        }
        if added { pendingReload = true }
        flushIfDue()
    }

    /// The `Dialogue:` line `ASSScriptBuilder` writes for a raw event line
    /// (`ReadOrder,Layer,Style,Name,MarginL,MarginR,MarginV,Effect,Text`), with its times
    /// rounded to the centiseconds the line carries.
    nonisolated static func scriptEvent(
        _ rawLine: String, start: Double, end: Double
    ) -> (start: Double, end: Double, identity: String)? {
        let fields = rawLine.split(separator: ",", maxSplits: 8, omittingEmptySubsequences: false)
        guard fields.count == 9, Int(fields[0]) != nil else { return nil }
        let tail = fields[2...].joined(separator: ",")
        let line = "Dialogue: \(fields[1]),\(ASSScriptBuilder.timestamp(start)),\(ASSScriptBuilder.timestamp(end)),\(tail)"
        return (scriptTime(start), scriptTime(end), line)
    }

    private nonisolated static func scriptTime(_ seconds: Double) -> Double {
        Double(Int((max(0, seconds) * 100).rounded())) / 100
    }

    /// A frame queued for the time before a seek is stale and goes. A pass that a reload in
    /// flight still needs does not: dropping it left the reload unfinished for good
    /// (`reloadInFlightRevision` set, no pass coming), every frame was then held for it, no
    /// track was ever loaded, and the subtitles stayed blank until the track was selected
    /// again. Starting playback at a resume point jumps the clock this way, sometimes just
    /// while the overlay's first canvas-size reload waits for its pass.
    private func dropStalePendingRender(at offset: TimeInterval) {
        guard let pending = pendingRender else { return }
        if pending.isRequiredReloadRender {
            pendingRender = (offset, pending.reloadRevision, true)
        } else {
            pendingRender = nil
        }
    }

    /// Safety net for the same stall from any other path: a reload in flight that still
    /// needs passes, with nothing rendering and nothing queued, gets its next pass.
    private func resumeStalledReloadIfNeeded() {
        guard let revision = reloadInFlightRevision,
              requiredReloadPasses > 0,
              !isRendering,
              pendingRender == nil else { return }
        requestRender(
            at: currentPlaybackTime() - subtitleDelaySeconds,
            reloadRevision: revision,
            isRequiredReloadRender: true
        )
    }

    /// New cues reach the renderer: the whole script the first time, after that only the new
    /// lines, added to its track at once (libass keeps the line on screen).
    private func flushIfDue() {
        resumeStalledReloadIfNeeded()
        guard pendingReload, let builder, let renderer else { return }
        guard reloadInFlightRevision == nil else { return }
        pendingReload = false
        if !hasLoadedInitialTrack {
            hasLoadedInitialTrack = true
            beginReload(renderer: renderer, builder: builder)
        } else {
            appendNewEvents(to: renderer)
        }
    }

    private func beginReload(renderer: LibassSubtitleRenderer, builder: ASSScriptBuilder) {
        reloadsSinceJump += 1
        reloadRevision &+= 1
        let revision = reloadRevision
        reloadInFlightRevision = revision
        requiredReloadPasses = 1
        loadedEventCount = events.count
        reloadSignal.send(.began)
        renderer.loadTrack(content: builder.script())
        let time = currentPlaybackTime() - subtitleDelaySeconds
        requestRender(at: time, reloadRevision: revision, isRequiredReloadRender: true)
    }

    /// Only the lines that came since the renderer last had them.
    private func appendNewEvents(to renderer: LibassSubtitleRenderer) {
        guard loadedEventCount < events.count else { return }
        let lines = events[loadedEventCount...].map { $0.identity }
        loadedEventCount = events.count
        addedLinesSinceJump += lines.count
        renderer.appendEvents(lines)
    }

    /// A frame for a time on the other side of the last skip, while the picture settles there,
    /// draws the engine's clock instead (it follows the frame on screen): the time read from
    /// AVPlayer can still be the old position.
    private func settledOffset(_ offset: TimeInterval) -> TimeInterval {
        guard let jump = lastJump, CACurrentMediaTime() - jump.at < Self.jumpSettleSeconds else { return offset }
        let elapsed = CACurrentMediaTime() - lastSourceTimeWallClock
        let running = player.state == .playing && clockIsRunning && elapsed >= 0 && elapsed < 0.5 ? elapsed : 0
        let clock = lastSourceTime + running - subtitleDelaySeconds
        let forward = jump.to > jump.from
        guard forward ? offset < clock - 0.5 : offset > clock + 0.5 else { return offset }
        if !notedJumpGuard {
            notedJumpGuard = true
            note(String(format: "a frame for %.1f s after the skip to %.1f s drew the clock's %.1f s", offset, jump.to, clock))
        }
        return clock
    }

    private func noteJump(from: Double, to: Double) {
        let at = CACurrentMediaTime()
        lastJump = (from, to, at)
        lastDrawnOffset = nil
        notedJumpGuard = false
        reloadsSinceJump = 0
        addedLinesSinceJump = 0
        afterSkipLineNotes = 0
        afterSkipIdentity = nil
        notedClockRuns = false
        note(String(format: "skip %.1f to %.1f s", from, to))
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, self.lastJump?.at == at else { return }
            self.note("3 s after the skip: \(self.reloadsSinceJump) whole-script loads, \(self.addedLinesSinceJump) lines added")
        }
    }

    /// Test builds: when the clock starts running after a skip (the picture waits for audio until then),
    /// and every 30 s how often a frame held the subtitle time instead of stepping it back.
    private func noteClockAfterSkip(wasRunning: Bool) {
        let now = CACurrentMediaTime()
        if clockIsRunning, !wasRunning, !notedClockRuns, let jump = lastJump, now - jump.at < 3 {
            notedClockRuns = true
            note("+\(Int((now - jump.at) * 1000)) ms after the skip: the clock runs")
        }
        if now - holdWindowStart >= 30 {
            if heldFrames > 0 {
                note(String(format: "the subtitle time held %ld times in %.0f s instead of stepping back, at most %.0f ms",
                            heldFrames, now - holdWindowStart, largestHeldStep * 1000))
            }
            heldFrames = 0
            largestHeldStep = 0
            holdWindowStart = now
        }
    }

    /// Test builds: for 2 s after a skip, every change of the lines drawn (at most 10 a skip), so a
    /// blink shows as a line, "no line" and the same line again.
    private func noteLinesAfterSkip(_ snapshot: ASSRenderSnapshot) {
        guard let jump = lastJump else { return }
        let ms = Int((CACurrentMediaTime() - jump.at) * 1000)
        guard ms <= 2000, afterSkipLineNotes < 10, snapshot.dialogueIdentity != afterSkipIdentity else { return }
        afterSkipIdentity = snapshot.dialogueIdentity
        afterSkipLineNotes += 1
        let lines = snapshot.dialogueIdentity.isEmpty ? "no line" : snapshot.dialogueIdentity.map { key -> String in
            let parts = key.split(separator: "|", maxSplits: 2)
            guard parts.count > 1, let start = Double(String(parts[0])), let end = Double(String(parts[1])) else { return "?" }
            return String(format: "%.2f–%.2f", start, end)
        }.joined(separator: ", ")
        note(String(format: "+%ld ms after the skip, frame for %.2f s: ", ms, snapshot.offset) + lines)
    }

    /// Test builds: a note in SubtitleTimingLog (the secondary subtitles' marked so).
    private func note(_ message: String) {
        SubtitleTimingLog.note(channel == .primary ? message : "secondary: " + message)
    }

    private static func fontsDirectory(itemID: String) -> URL {
        let component = (itemID as NSString).lastPathComponent
        let safeID = component.isEmpty || component == ".." ? "item" : component
        let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ass-fonts", isDirectory: true)
            .appendingPathComponent(safeID, isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private nonisolated static func allFontsPresent(_ fonts: [FontAttachment], in directory: URL) -> Bool {
        fonts.allSatisfy { font in
            let name = (font.filename as NSString).lastPathComponent
            return name.isEmpty || FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path)
        }
    }

    private nonisolated static func write(_ fonts: [FontAttachment], to directory: URL) {
        for font in fonts {
            let name = (font.filename as NSString).lastPathComponent
            guard !name.isEmpty else { continue }
            let destination = directory.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: destination.path) {
                try? font.data.write(to: destination, options: .atomic)
            }
        }
    }

    private nonisolated static let registeredFontsLock = NSLock()
    private nonisolated(unsafe) static var registeredFontNames = Set<String>()

    private nonisolated static func registerFontsAsync(fonts: [FontAttachment], in directory: URL) {
        Task.detached(priority: .utility) {
            for font in fonts {
                let name = (font.filename as NSString).lastPathComponent
                guard !name.isEmpty, !font.data.isEmpty else { continue }
                let shouldRegister: Bool = registeredFontsLock.withLock {
                    if registeredFontNames.contains(name) { return false }
                    registeredFontNames.insert(name)
                    return true
                }
                guard shouldRegister else { continue }
                var error: Unmanaged<CFError>?
                CTFontManagerRegisterFontsForURL(directory.appendingPathComponent(name) as CFURL, .process, &error)
            }

            guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return }
            for file in files {
                let ext = file.pathExtension.lowercased()
                guard ext == "ttf" || ext == "otf" || ext == "ttc" || ext == "woff" else { continue }
                let filename = file.lastPathComponent
                let shouldRegister: Bool = registeredFontsLock.withLock {
                    if registeredFontNames.contains(filename) { return false }
                    registeredFontNames.insert(filename)
                    return true
                }
                guard shouldRegister else { continue }
                var error: Unmanaged<CFError>?
                CTFontManagerRegisterFontsForURL(file as CFURL, .process, &error)
            }
        }
    }
}
