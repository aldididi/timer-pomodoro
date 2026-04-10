import Foundation
import UserNotifications

final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    static let breakEndCategory = "BREAK_END"
    static let startSessionAction = "START_SESSION"

    private let center = UNUserNotificationCenter.current()
    private var hasRequestedAuthorization = false
    var onStartSessionAction: (() -> Void)?

    private override init() {
        super.init()
        center.delegate = self
        configureCategories()
    }

    func requestAuthorizationIfNeeded() {
        guard !hasRequestedAuthorization else { return }
        hasRequestedAuthorization = true

        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
            // Authorization result is handled by system settings.
        }
    }

    func postPhaseCompletedNotification(completedMode: TimerMode) {
        let content = UNMutableNotificationContent()
        switch completedMode {
        case .focus:
            content.title = "Focus session finished"
            content.body = "Great work. Time for a break."
        case .shortBreak, .longBreak:
            content.title = "Break finished"
            content.body = "Ready to start your next focus session."
            content.categoryIdentifier = Self.breakEndCategory
        }
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        center.add(request) { _ in
            // No-op: failing to post should not break timer flow.
        }
    }

    private func configureCategories() {
        let startSession = UNNotificationAction(
            identifier: Self.startSessionAction,
            title: "Start Session"
        )
        let breakEnd = UNNotificationCategory(
            identifier: Self.breakEndCategory,
            actions: [startSession],
            intentIdentifiers: []
        )
        center.setNotificationCategories([breakEnd])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == Self.startSessionAction {
            onStartSessionAction?()
        }
        completionHandler()
    }
}
