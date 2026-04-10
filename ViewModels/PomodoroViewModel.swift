import Combine
import Foundation
import AppKit

final class PomodoroViewModel: ObservableObject {
    @Published var mode: TimerMode
    @Published private(set) var state: TimerState
    @Published private(set) var remainingSeconds: TimeInterval
    @Published private(set) var completedPomodoros: Int
    @Published var focusMinutes: Int
    @Published var shortBreakMinutes: Int
    @Published var longBreakMinutes: Int
    @Published var taskName: String
    @Published private(set) var sessions: [PomodoroSession]
    @Published var soundEnabled: Bool
    @Published var isAnalyticsPresented: Bool
    @Published private(set) var breakJustEnded: Bool

    private var timerCancellable: AnyCancellable?
    private let notificationService: NotificationService
    private let soundAlertService: SoundAlertService
    private let settingsStore: SettingsStore
    private let sessionStore: SessionStore
    private let minuteRange = 1...180
    private let tickInterval: TimeInterval = 0.5
    private let cycleLength = 4

    private var phaseDuration: TimeInterval
    private var phaseStartedAt: Date?
    private var elapsedBeforeCurrentRun: TimeInterval = 0

    private var sessionTaskName: String?
    private var taskSegmentStartedAt: Date?
    private var taskSegmentElapsedWhilePaused: TimeInterval = 0
    private var pausedTaskNameSnapshot: String = ""

    init(
        mode: TimerMode = .focus,
        notificationService: NotificationService = .shared,
        soundAlertService: SoundAlertService = .shared,
        settingsStore: SettingsStore = SettingsStore(),
        sessionStore: SessionStore = SessionStore()
    ) {
        let settings = settingsStore.load()
        self.mode = mode
        self.state = .idle
        self.completedPomodoros = 0
        self.focusMinutes = settings.focusMinutes
        self.shortBreakMinutes = settings.shortBreakMinutes
        self.longBreakMinutes = settings.longBreakMinutes
        self.taskName = ""
        self.sessions = sessionStore.load()
        self.soundEnabled = settings.soundEnabled
        self.isAnalyticsPresented = false
        self.breakJustEnded = false
        self.phaseDuration = mode.defaultDuration
        self.remainingSeconds = mode.defaultDuration
        self.notificationService = notificationService
        self.soundAlertService = soundAlertService
        self.settingsStore = settingsStore
        self.sessionStore = sessionStore
        self.phaseDuration = seconds(for: mode)
        self.remainingSeconds = self.phaseDuration

        notificationService.onStartSessionAction = { [weak self] in
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
                self?.startFromNotificationAction()
            }
        }
    }

    var formattedTime: String {
        let totalSeconds = max(Int(remainingSeconds.rounded(.down)), 0)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var modeTitle: String {
        mode.title
    }

    var hasActiveTask: Bool {
        mode == .focus && ((state == .running && !taskName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) || sessionTaskName != nil)
    }

    var progress: Double {
        guard phaseDuration > 0 else { return 0 }
        return min(max((phaseDuration - remainingSeconds) / phaseDuration, 0), 1)
    }

    var canStart: Bool {
        state != .running
    }

    var canPause: Bool {
        state == .running
    }

    var canReset: Bool {
        state != .idle || Int(remainingSeconds.rounded()) != Int(seconds(for: mode))
    }

    var menuBarTitle: String {
        if breakJustEnded {
            return "● ▶"
        }
        if state == .running {
            return "● \(formattedTime)"
        }
        return "⏱"
    }

    func updateFocusMinutes(_ value: Int) {
        let parsed = min(max(value, minuteRange.lowerBound), minuteRange.upperBound)
        focusMinutes = parsed
        persistSettings()
        refreshPhaseIfNeeded(for: .focus)
    }

    func updateShortBreakMinutes(_ value: Int) {
        let parsed = min(max(value, minuteRange.lowerBound), minuteRange.upperBound)
        shortBreakMinutes = parsed
        persistSettings()
        refreshPhaseIfNeeded(for: .shortBreak)
    }

    func updateLongBreakMinutes(_ value: Int) {
        let parsed = min(max(value, minuteRange.lowerBound), minuteRange.upperBound)
        longBreakMinutes = parsed
        persistSettings()
        refreshPhaseIfNeeded(for: .longBreak)
    }

    func toggleSoundEnabled(_ enabled: Bool) {
        soundEnabled = enabled
        persistSettings()
    }

    func selectMode(_ selected: TimerMode) {
        guard state != .running else { return }
        mode = selected
        phaseDuration = seconds(for: selected)
        remainingSeconds = phaseDuration
        state = .idle
        elapsedBeforeCurrentRun = 0
        phaseStartedAt = nil
        breakJustEnded = false
    }

    func start() {
        guard state != .running else { return }
        breakJustEnded = false
        state = .running
        notificationService.requestAuthorizationIfNeeded()
        phaseStartedAt = Date()
        lockOrResumeTaskSegmentIfNeeded()
        startTimer()
    }

    func pause() {
        guard state == .running else { return }
        elapsedBeforeCurrentRun = elapsedInCurrentPhase(at: Date())
        phaseStartedAt = nil
        pauseTaskTrackingIfNeeded()
        stopTimer()
        state = .paused
    }

    func reset() {
        persistTaskSegmentIfEligible(minimumSeconds: 5)
        clearTaskTracking()
        stopTimer()
        phaseDuration = seconds(for: mode)
        remainingSeconds = phaseDuration
        elapsedBeforeCurrentRun = 0
        phaseStartedAt = nil
        breakJustEnded = false
        state = .idle
    }

    func stopTask() {
        persistTaskSegmentIfEligible(minimumSeconds: 5)
        clearTaskTracking()
    }

    func skip() {
        completeCurrentPhase(wasSkipped: true)
    }

    func toggleStartPause() {
        state == .running ? pause() : start()
    }

    func clearAllSessions() {
        sessions = []
        sessionStore.clear()
    }

    deinit {
        stopTimer()
    }

    private func startTimer() {
        stopTimer()

        timerCancellable = Timer.publish(every: tickInterval, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tick(now: Date())
            }
    }

    private func stopTimer() {
        timerCancellable?.cancel()
        timerCancellable = nil
    }

    private func tick(now: Date) {
        guard state == .running else { return }
        let elapsed = elapsedInCurrentPhase(at: now)
        remainingSeconds = max(phaseDuration - elapsed, 0)

        if remainingSeconds <= 0 {
            completeCurrentPhase(wasSkipped: false)
        }
    }

    private func elapsedInCurrentPhase(at now: Date) -> TimeInterval {
        let runElapsed = phaseStartedAt.map { now.timeIntervalSince($0) } ?? 0
        return elapsedBeforeCurrentRun + max(runElapsed, 0)
    }

    private func completeCurrentPhase(wasSkipped: Bool) {
        let completedMode = mode
        let elapsedInPhase = Int(max(min(elapsedInCurrentPhase(at: Date()), phaseDuration), 0).rounded())

        if completedMode == .focus && !wasSkipped {
            completedPomodoros += 1
        }

        if completedMode == .focus {
            persistTaskSegmentIfEligible(minimumSeconds: wasSkipped ? 5 : 1)
            clearTaskTracking()
        }

        appendSession(
            PomodoroSession(
                phaseRaw: completedMode.rawValue,
                taskName: sessionTaskName ?? taskName.trimmingCharacters(in: .whitespacesAndNewlines),
                wasSkipped: wasSkipped,
                elapsedSeconds: elapsedInPhase
            )
        )

        if !wasSkipped {
            notificationService.postPhaseCompletedNotification(completedMode: completedMode)
            soundAlertService.playCompletionSoundIfEnabled(soundEnabled)
        }

        if completedMode.isBreak && !wasSkipped {
            breakJustEnded = true
        }

        phaseStartedAt = nil
        elapsedBeforeCurrentRun = 0
        mode = nextMode(after: completedMode)
        phaseDuration = seconds(for: mode)
        remainingSeconds = phaseDuration
        if state == .running {
            phaseStartedAt = Date()
        }
    }

    private func nextMode(after completedMode: TimerMode) -> TimerMode {
        switch completedMode {
        case .focus:
            return completedPomodoros % cycleLength == 0 ? .longBreak : .shortBreak
        case .shortBreak, .longBreak:
            return .focus
        }
    }

    private func seconds(for mode: TimerMode) -> TimeInterval {
        switch mode {
        case .focus:
            return TimeInterval(focusMinutes * 60)
        case .shortBreak:
            return TimeInterval(shortBreakMinutes * 60)
        case .longBreak:
            return TimeInterval(longBreakMinutes * 60)
        }
    }

    private func refreshPhaseIfNeeded(for updatedMode: TimerMode) {
        guard mode == updatedMode, state != .running else { return }
        phaseDuration = seconds(for: updatedMode)
        remainingSeconds = phaseDuration
        elapsedBeforeCurrentRun = 0
    }

    private func lockOrResumeTaskSegmentIfNeeded() {
        guard mode == .focus else { return }
        let sanitizedTask = taskName.trimmingCharacters(in: .whitespacesAndNewlines)

        // Rename-on-pause flow: save old tracked task if paused elapsed >= 60s.
        if state == .running,
           let lockedTask = sessionTaskName,
           !pausedTaskNameSnapshot.isEmpty,
           pausedTaskNameSnapshot != sanitizedTask {
            if Int(taskSegmentElapsedWhilePaused.rounded()) >= 60 {
                appendSession(
                    PomodoroSession(
                        phaseRaw: TimerMode.focus.rawValue,
                        taskName: lockedTask,
                        wasSkipped: false,
                        elapsedSeconds: Int(taskSegmentElapsedWhilePaused.rounded())
                    )
                )
            }
            sessionTaskName = nil
            taskSegmentElapsedWhilePaused = 0
        }

        if state == .running, sessionTaskName == nil, !sanitizedTask.isEmpty {
            sessionTaskName = sanitizedTask
        }

        if let sessionTaskName, !sessionTaskName.isEmpty {
            taskSegmentStartedAt = Date()
        }
    }

    private func pauseTaskTrackingIfNeeded() {
        guard mode == .focus, let segmentStart = taskSegmentStartedAt else { return }
        taskSegmentElapsedWhilePaused += Date().timeIntervalSince(segmentStart)
        taskSegmentStartedAt = nil
        pausedTaskNameSnapshot = taskName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func persistTaskSegmentIfEligible(minimumSeconds: Int) {
        guard mode == .focus else { return }
        let sanitizedTask = (sessionTaskName ?? taskName).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sanitizedTask.isEmpty else { return }

        var elapsed = taskSegmentElapsedWhilePaused
        if let segmentStart = taskSegmentStartedAt, state == .running {
            elapsed += Date().timeIntervalSince(segmentStart)
        }

        guard Int(elapsed.rounded()) >= minimumSeconds else { return }
        appendSession(
            PomodoroSession(
                phaseRaw: TimerMode.focus.rawValue,
                taskName: sanitizedTask,
                wasSkipped: false,
                elapsedSeconds: Int(elapsed.rounded())
            )
        )
    }

    private func clearTaskTracking() {
        sessionTaskName = nil
        taskSegmentStartedAt = nil
        taskSegmentElapsedWhilePaused = 0
        pausedTaskNameSnapshot = ""
        taskName = ""
    }

    private func appendSession(_ session: PomodoroSession) {
        sessions.insert(session, at: 0)
        sessionStore.save(sessions)
    }

    private func persistSettings() {
        settingsStore.save(
            TimerSettings(
                focusMinutes: focusMinutes,
                shortBreakMinutes: shortBreakMinutes,
                longBreakMinutes: longBreakMinutes,
                soundEnabled: soundEnabled
            )
        )
    }

    private func startFromNotificationAction() {
        guard mode == .focus, state != .running else { return }
        start()
    }
}
