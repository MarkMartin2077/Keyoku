import SwiftUI
import CoreSpotlight

/// Main dashboard presenter that serves as the primary entry point after authentication.
///
/// Manages deck display (recent, studied, sorted), deck creation with free-tier limit enforcement,
/// and a first-deck premium prompt. Also handles deep links, push notifications, Spotlight indexing,
/// and quick actions — all of which route to the appropriate screen.
@Observable
@MainActor
class HomePresenter {

    private let interactor: HomeInteractor
    private let router: HomeRouter

    /// An event from outside the app that arrived before decks loaded.
    private var waitingLaunchEvent: LaunchEvent?
    static let launchEventLifetime: TimeInterval = 15

    // MARK: - User Data

    var userName: String? {
        interactor.currentUser?.commonNameCalculated
    }

    var greeting: String? {
        guard let name = userName else { return nil }
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12:  return "Good morning, \(name)"
        case 12..<17: return "Good afternoon, \(name)"
        default:      return "Good evening, \(name)"
        }
    }

    // MARK: - Dashboard Data

    var decks: [DeckModel] {
        interactor.decks
    }

    var recentDecks: [DeckModel] {
        decks.sorted {
            if $0.clickCount != $1.clickCount {
                return $0.clickCount > $1.clickCount
            }
            return $0.createdAt > $1.createdAt
        }
    }

    // Computes due count per deck once, sorts by that count — O(N·M + N·logN).
    var dueDecks: [DeckModel] {
        decks
            .compactMap { deck -> (DeckModel, Int)? in
                let count = deck.dueCount
                return count > 0 ? (deck, count) : nil
            }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
    }

    // Short-circuits on first match — does not trigger dueDecks recomputation.
    var hasDueDecks: Bool {
        decks.contains { $0.flashcards.contains { $0.isDue } }
    }

    // Single O(N·M) pass — does not call dueDecks.
    var totalDueCardCount: Int {
        decks.flatMap(\.flashcards).filter { $0.isDue }.count
    }

    // Short-circuits on first match.
    var hasStillLearningCards: Bool {
        decks.contains { $0.flashcards.contains { !$0.isLearned } }
    }

    // Single O(N·M) pass.
    var stillLearningTotalCount: Int {
        decks.reduce(0) { $0 + $1.flashcards.filter { !$0.isLearned }.count }
    }

    // Single O(N·M) pass without sort.
    var stillLearningDeckCount: Int {
        Set(decks.flatMap(\.flashcards).filter { !$0.isLearned }.compactMap(\.deckId)).count
    }

    /// What "Study Now" would start: due reviews first, then new cards.
    var studyQueue: StudyQueue {
        StudyQueue(decks: decks)
    }

    var useCompactPracticeLayout: Bool {
        interactor.homePracticeLayout == .compact
    }

    var sortedDecks: [DeckModel] {
        decks.sorted { $0.createdAt > $1.createdAt }
    }

    var isPremium: Bool {
        interactor.isPremium
    }

    var freeTierDeckLimit: Int {
        interactor.freeTierDeckLimit
    }

    var canCreateDeck: Bool {
        isPremium || decks.count < freeTierDeckLimit
    }

    init(interactor: HomeInteractor, router: HomeRouter) {
        self.interactor = interactor
        self.router = router
    }

    // MARK: - Lifecycle

    func onFirstAppear(delegate: HomeDelegate) {
        interactor.loadDecks()
        interactor.trackEvent(event: Event.onFirstAppear(delegate: delegate))
        schedulePushNotifications()
        checkPendingQuickAction()
    }

    func onViewAppear(delegate: HomeDelegate) {
        interactor.trackScreenEvent(event: Event.onAppear(delegate: delegate))

        if interactor.pendingRatingPrompt {
            interactor.clearPendingRatingPrompt()
            interactor.recordRatingPromptShown()
            interactor.trackEvent(event: Event.ratingPromptShown)
            AppStoreRatingsHelper.requestRatingsReview()
        }
    }

    private func checkPendingQuickAction() {
        guard let actionType = AppDelegate.pendingQuickAction else { return }
        AppDelegate.pendingQuickAction = nil

        interactor.trackEvent(event: Event.quickActionOpen(actionType: actionType))

        switch actionType {
        case "com.keyoku.create":
            guard canCreateDeck else {
                interactor.trackEvent(event: Event.onCreateDeckLimitHit)
                router.showPaywallView(delegate: PaywallDelegate(source: "home_deck_limit"))
                return
            }
            showCreateDeckWithPaywallCheck()
        default:
            break
        }
    }

    func onViewDisappear(delegate: HomeDelegate) {
        interactor.trackEvent(event: Event.onDisappear(delegate: delegate))
    }

    // MARK: - Actions

    func onDeckPressed(deck: DeckModel) {
        interactor.trackEvent(event: Event.onDeckPressed(deck: deck))

        if let latest = interactor.getDeck(id: deck.deckId) {
            let updated = DeckModel(
                deckId: latest.deckId,
                name: latest.name,
                color: latest.color,
                imageUrl: latest.imageUrl,
                sourceText: latest.sourceText,
                createdAt: latest.createdAt,
                flashcards: latest.flashcards,
                clickCount: latest.clickCount + 1,
                lastStudiedAt: latest.lastStudiedAt
            )
            try? interactor.updateDeck(updated)
        }

        router.showDeckDetailView(deck: deck)
    }

    func onCreatePressed() {
        interactor.trackEvent(event: Event.onCreatePressed)

        guard canCreateDeck else {
            interactor.trackEvent(event: Event.onCreateDeckLimitHit)
            router.showPaywallView(delegate: PaywallDelegate(source: "home_deck_limit"))
            return
        }

        showCreateDeckWithPaywallCheck()
    }

    private func showCreateDeckWithPaywallCheck() {
        let deckCountBefore = interactor.decks.count

        router.showCreateContentView(onDismiss: { [weak self] in
            guard let self else { return }

            let newDeckCount = interactor.decks.count
            let newDeckCreated = newDeckCount > deckCountBefore

            if newDeckCreated, newDeckCount >= 3 {
                AppStoreRatingsHelper.requestRatingsReview()
            }
        })
    }

    func onViewAllDecksPressed() {
        interactor.trackEvent(event: Event.onViewAllDecksPressed)
        router.showDecksView(delegate: DecksDelegate())
    }

    func onReviewDueInfoPressed() {
        interactor.trackEvent(event: Event.onReviewDueInfoPressed)
        router.showSimpleAlert(
            title: "Review Due",
            subtitle: "These are cards you've already learned, now scheduled for re-testing. Reviewing at the right time — called spaced repetition — is the most effective way to move knowledge into long-term memory. The better you know a card, the less often it comes back."
        )
    }

    func onStillLearningInfoPressed() {
        interactor.trackEvent(event: Event.onStillLearningInfoPressed)
        router.showSimpleAlert(
            title: "Still Learning",
            subtitle: "These are cards you haven't fully learned yet. Each time you swipe left on a card during practice, it gets added here so you can keep working on it. The ones you've struggled with most appear first."
        )
    }

    func onDueForReviewDeckPressed(deck: DeckModel) {
        interactor.trackEvent(event: Event.onDueForReviewDeckPressed(deck: deck))
        router.showDeckDetailView(deck: deck)
    }

    func onStudyNowPressed() {
        let queue = studyQueue
        interactor.trackEvent(event: Event.onStudyNowPressed(dueCount: queue.dueCount, newCount: queue.newCount))
        guard !queue.isEmpty else { return }
        router.showCrossDeckPracticeView(session: .studyNow, decks: decks)
    }

    func onStillLearningPressed() {
        interactor.trackEvent(event: Event.onStillLearningPressed)
        router.showCrossDeckPracticeView(session: .stillLearning, decks: decks)
    }

    func onReviewDuePressed() {
        interactor.trackEvent(event: Event.onReviewDuePressed)
        router.showCrossDeckPracticeView(session: .reviewDue, decks: decks)
    }

    /// Runs an event from outside the app, or holds it until decks have loaded if it needs them.
    func onLaunchEvent(_ event: LaunchEvent) {
        guard !event.needsDecks || !decks.isEmpty else {
            waitingLaunchEvent = event
            return
        }
        waitingLaunchEvent = nil

        switch event.source {
        case .url(let url):                         handleDeepLink(url: url)
        case .spotlight(let activity):              handleSpotlightActivity(activity)
        case .pushNotification(let notification):   handlePushNotificationRecieved(notification: notification)
        case .quickAction(let notification):        handleQuickAction(notification: notification)
        }
    }

    func onDecksLoaded(at date: Date = Date()) {
        guard let event = waitingLaunchEvent, !decks.isEmpty else { return }
        waitingLaunchEvent = nil
        // Opening a screen long after the tap would interrupt whatever the learner is doing by then.
        guard date.timeIntervalSince(event.dateReceived) < Self.launchEventLifetime else { return }
        onLaunchEvent(event)
    }

    func handleDeepLink(url: URL) {
        interactor.trackEvent(event: Event.deepLinkStart)

        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            interactor.trackEvent(event: Event.deepLinkNoQueryItems)
            return
        }

        let queryItems = components.queryItems ?? []
        // Any app can open these links, so a repeated name must not crash.
        let params = Dictionary(queryItems.compactMap { item in
            item.value.map { (item.name, $0) }
        }, uniquingKeysWith: { first, _ in first })

        interactor.trackEvent(event: Event.deepLinkSuccess)
        routeDeepLink(host: components.host, params: params)
    }

    private func routeDeepLink(host: String?, params: [String: String]) {
        switch host {
        case "deck":
            if let id = params["id"], let deck = interactor.getDeck(id: id) {
                router.showDeckDetailView(deck: deck)
            }
        case "study":
            onStudyNowPressed()
        case "create":
            guard canCreateDeck else {
                interactor.trackEvent(event: Event.onCreateDeckLimitHit)
                router.showPaywallView(delegate: PaywallDelegate(source: "home_deck_limit"))
                return
            }
            showCreateDeckWithPaywallCheck()
        default:
            break
        }
    }

    func handlePushNotificationRecieved(notification: Notification) {
        interactor.trackEvent(event: Event.pushNotifStart)

        guard
            let userInfo = notification.userInfo,
            !userInfo.isEmpty else {
            interactor.trackEvent(event: Event.pushNotifNoData)
            return
        }

        interactor.trackEvent(event: Event.pushNotifSuccess)

        if let notificationId = userInfo["notification_id"] as? String {
            handleNotificationAction(id: notificationId)
        }
    }

    private func handleNotificationAction(id: String) {
        interactor.trackEvent(event: Event.pushNotifAction(notificationId: id))

        if id.hasPrefix("study") {
            if let deck = sortedDecks.first {
                router.showDeckDetailView(deck: deck)
            }
        } else if id.hasPrefix("create") {
            showCreateDeckWithPaywallCheck()
        }
    }
    
    func schedulePushNotifications() {
        interactor.schedulePushNotificationsForTheNextWeek(
            dueCount: totalDueCardCount,
            stillLearningCount: stillLearningTotalCount
        )
    }
    
    func onDevSettingsPressed() {
        #if MOCK || DEV
        interactor.trackEvent(event: Event.onDevSettings)
        router.showDevSettingsView()
        #else
        interactor.trackEvent(event: Event.onDevSettingsFail)
        #endif
    }
    
    // MARK: - Spotlight

    func handleSpotlightActivity(_ userActivity: NSUserActivity) {
        guard let identifier = userActivity.userInfo?[CSSearchableItemActivityIdentifier] as? String else {
            interactor.trackEvent(event: Event.spotlightOpenFail)
            return
        }

        guard let parsed = interactor.parseSpotlightIdentifier(identifier) else {
            interactor.trackEvent(event: Event.spotlightOpenFail)
            return
        }

        interactor.trackEvent(event: Event.spotlightOpen(type: parsed.type, id: parsed.id))
        routeDeepLink(host: parsed.type, params: ["id": parsed.id])
    }

    // MARK: - Quick Actions

    func handleQuickAction(notification: Notification) {
        guard let actionType = notification.userInfo?["action_type"] as? String else {
            interactor.trackEvent(event: Event.quickActionFail)
            return
        }

        interactor.trackEvent(event: Event.quickActionOpen(actionType: actionType))

        switch actionType {
        case "com.keyoku.create":
            guard canCreateDeck else {
                interactor.trackEvent(event: Event.onCreateDeckLimitHit)
                router.showPaywallView(delegate: PaywallDelegate(source: "home_deck_limit"))
                return
            }
            showCreateDeckWithPaywallCheck()
        default:
            break
        }
    }
}

extension HomePresenter {

    enum Event: LoggableEvent {
        case onFirstAppear(delegate: HomeDelegate)
        case onAppear(delegate: HomeDelegate)
        case onDisappear(delegate: HomeDelegate)
        case onDeckPressed(deck: DeckModel)
        case onCreatePressed
        case onViewAllDecksPressed
        case deepLinkStart
        case deepLinkNoQueryItems
        case deepLinkSuccess
        case pushNotifStart
        case pushNotifNoData
        case pushNotifSuccess
        case pushNotifAction(notificationId: String)
        case onDevSettings
        case onDevSettingsFail
        case spotlightOpen(type: String, id: String)
        case spotlightOpenFail
        case quickActionOpen(actionType: String)
        case quickActionFail
        case onCreateDeckLimitHit
        case onDueForReviewDeckPressed(deck: DeckModel)
        case onStillLearningPressed
        case onReviewDuePressed
        case onStudyNowPressed(dueCount: Int, newCount: Int)
        case onReviewDueInfoPressed
        case onStillLearningInfoPressed
        case ratingPromptShown

        var eventName: String {
            switch self {
            case .onFirstAppear:            return "HomeView_FirstAppear"
            case .onAppear:                 return "HomeView_Appear"
            case .onDisappear:              return "HomeView_Disappear"
            case .onDeckPressed:            return "HomeView_Deck_Pressed"
            case .onCreatePressed:          return "HomeView_Create_Pressed"
            case .onViewAllDecksPressed:    return "HomeView_ViewAllDecks_Pressed"
            case .deepLinkStart:            return "HomeView_DeepLink_Start"
            case .deepLinkNoQueryItems:     return "HomeView_DeepLink_NoItems"
            case .deepLinkSuccess:          return "HomeView_DeepLink_Success"
            case .pushNotifStart:           return "HomeView_PushNotif_Start"
            case .pushNotifNoData:          return "HomeView_PushNotif_NoItems"
            case .pushNotifSuccess:         return "HomeView_PushNotif_Success"
            case .pushNotifAction:          return "HomeView_PushNotif_Action"
            case .onDevSettings:            return "HomeView_DevSettings"
            case .onDevSettingsFail:        return "HomeView_DevSettings_Fail"
            case .spotlightOpen:            return "HomeView_Spotlight_Open"
            case .spotlightOpenFail:        return "HomeView_Spotlight_Open_Fail"
            case .quickActionOpen:          return "HomeView_QuickAction_Open"
            case .quickActionFail:          return "HomeView_QuickAction_Fail"
            case .onCreateDeckLimitHit:             return "HomeView_DeckLimit_Hit"
            case .onDueForReviewDeckPressed:         return "HomeView_DueForReview_Deck_Pressed"
            case .onStillLearningPressed:            return "HomeView_StillLearning_Pressed"
            case .onReviewDuePressed:                return "HomeView_ReviewDue_Pressed"
            case .onStudyNowPressed:                 return "HomeView_StudyNow_Pressed"
            case .onReviewDueInfoPressed:            return "HomeView_ReviewDue_Info_Pressed"
            case .onStillLearningInfoPressed:        return "HomeView_StillLearning_Info_Pressed"
            case .ratingPromptShown:                 return "HomeView_RatingPrompt_Shown"
            }
        }

        var parameters: [String: Any]? {
            switch self {
            case .onFirstAppear(delegate: let delegate), .onAppear(delegate: let delegate), .onDisappear(delegate: let delegate):
                return delegate.eventParameters
            case .onDeckPressed(deck: let deck):
                return deck.eventParameters
            case .pushNotifAction(notificationId: let notificationId):
                return ["notification_id": notificationId]
            case .spotlightOpen(type: let type, id: let id):
                return ["spotlight_type": type, "spotlight_id": id]
            case .quickActionOpen(actionType: let actionType):
                return ["action_type": actionType]
            case .onStudyNowPressed(dueCount: let dueCount, newCount: let newCount):
                return ["due_count": dueCount, "new_count": newCount]
            case .onDueForReviewDeckPressed(deck: let deck):
                return deck.eventParameters
            default:
                return nil
            }
        }

        var type: LogType {
            switch self {
            case .onDevSettingsFail:
                return .severe
            default:
                return .analytic
            }
        }
    }

}
