import SwiftUI

@MainActor
struct CoreInteractor: GlobalInteractor {
    private let appState: AppState
    private let authManager: AuthManager
    private let userManager: UserManager
    private let logManager: LogManager
    private let abTestManager: ABTestManager
    private let purchaseManager: PurchaseManager
    private let pushManager: PushManager
    private let hapticManager: HapticManager
    private let soundEffectManager: SoundEffectManager
    private let flashcardManager: FlashcardManager
    private let quizManager: QuizManager
    private let spotlightManager: SpotlightManager
    private let streakManager: StreakManager
    private let flashcardGenerationManager: FlashcardGenerationManager
    private let quizGenerationManager: QuizGenerationManager
    private let textScanManager: TextScanManager
    private let cardFileManager: CardFileManager

    init(container: DependencyContainer) {
        guard
            let appState = container.resolve(AppState.self),
            let authManager = container.resolve(AuthManager.self),
            let userManager = container.resolve(UserManager.self),
            let logManager = container.resolve(LogManager.self),
            let abTestManager = container.resolve(ABTestManager.self),
            let purchaseManager = container.resolve(PurchaseManager.self),
            let pushManager = container.resolve(PushManager.self),
            let hapticManager = container.resolve(HapticManager.self),
            let soundEffectManager = container.resolve(SoundEffectManager.self),
            let flashcardManager = container.resolve(FlashcardManager.self),
            let quizManager = container.resolve(QuizManager.self),
            let spotlightManager = container.resolve(SpotlightManager.self),
            let streakManager = container.resolve(StreakManager.self, key: Dependencies.streakConfiguration.streakKey),
            let flashcardGenerationManager = container.resolve(FlashcardGenerationManager.self),
            let quizGenerationManager = container.resolve(QuizGenerationManager.self),
            let textScanManager = container.resolve(TextScanManager.self),
            let cardFileManager = container.resolve(CardFileManager.self)
        else {
            fatalError("CoreInteractor: One or more managers not registered in DependencyContainer. Check Dependencies.swift initialization.")
        }

        self.appState = appState
        self.authManager = authManager
        self.userManager = userManager
        self.logManager = logManager
        self.abTestManager = abTestManager
        self.purchaseManager = purchaseManager
        self.pushManager = pushManager
        self.hapticManager = hapticManager
        self.soundEffectManager = soundEffectManager
        self.flashcardManager = flashcardManager
        self.quizManager = quizManager
        self.spotlightManager = spotlightManager
        self.streakManager = streakManager
        self.flashcardGenerationManager = flashcardGenerationManager
        self.quizGenerationManager = quizGenerationManager
        self.textScanManager = textScanManager
        self.cardFileManager = cardFileManager
    }
    
    // MARK: APP STATE
    
    var startingModuleId: String {
        appState.startingModuleId
    }

    // MARK: AuthManager
    
    var auth: UserAuthInfo? {
        authManager.auth
    }
    
    func getAuthId() throws -> String {
        try authManager.getAuthId()
    }
    
    func signInAnonymously() async throws -> (user: UserAuthInfo, isNewUser: Bool) {
        try await authManager.signInAnonymously()
    }

    /// Signs out Firebase Auth only, without tearing down other managers.
    /// Used before SSO sign-in to avoid the `credentialAlreadyInUse` link conflict.
    func signOutAuthOnly() throws {
        try authManager.signOut()
    }

    func signInApple() async throws -> (user: UserAuthInfo, isNewUser: Bool) {
        try await authManager.signInApple()
    }
    
    func signInGoogle() async throws -> (user: UserAuthInfo, isNewUser: Bool) {
        guard let clientId = Constants.firebaseAppClientId else {
            throw AppError("Firebase not configured or clientID missing")
        }
        return try await authManager.signInGoogle(GIDClientID: clientId)
    }
    
    // MARK: UserManager
    
    var currentUser: UserModel? {
        userManager.currentUser
    }
    
    func getUser(userId: String) async throws -> UserModel {
        try await userManager.getUser(userId: userId)
    }
    
    func saveOnboardingComplete() async throws {
        try await userManager.saveOnboardingCompleteForCurrentUser()
    }

    func saveFirstDeckCreated() async throws {
        try await userManager.saveFirstDeckCreatedForCurrentUser()
    }

    func markFirstPracticeComplete() async throws {
        try await userManager.saveFirstPracticeCompleteForCurrentUser()
    }

    var completedSessionCount: Int {
        UserDefaults.standard.integer(forKey: "practice_completed_session_count")
    }

    func incrementSessionCount() {
        let current = UserDefaults.standard.integer(forKey: "practice_completed_session_count")
        UserDefaults.standard.set(current + 1, forKey: "practice_completed_session_count")
    }

    var pendingRatingPrompt: Bool {
        UserDefaults.standard.bool(forKey: "pending_rating_prompt")
    }

    func setPendingRatingPrompt() {
        UserDefaults.standard.set(true, forKey: "pending_rating_prompt")
    }

    func clearPendingRatingPrompt() {
        UserDefaults.standard.removeObject(forKey: "pending_rating_prompt")
    }

    func recordRatingPromptShown() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "rating_prompt_last_date")
        UserDefaults.standard.set(0, forKey: "rating_sessions_since_prompt")
    }

    var lastRatingPromptDate: Date? {
        let interval = UserDefaults.standard.double(forKey: "rating_prompt_last_date")
        guard interval > 0 else { return nil }
        return Date(timeIntervalSince1970: interval)
    }

    var sessionsSinceLastRatingPrompt: Int {
        UserDefaults.standard.integer(forKey: "rating_sessions_since_prompt")
    }

    func incrementSessionsSinceLastRatingPrompt() {
        let current = UserDefaults.standard.integer(forKey: "rating_sessions_since_prompt")
        UserDefaults.standard.set(current + 1, forKey: "rating_sessions_since_prompt")
    }

    // MARK: Paywall Cadence

    var paywallLastShownDate: Date? {
        let interval = UserDefaults.standard.double(forKey: "paywall_last_shown_date")
        guard interval > 0 else { return nil }
        return Date(timeIntervalSince1970: interval)
    }

    var sessionsSinceLastPaywall: Int {
        UserDefaults.standard.integer(forKey: "sessions_since_last_paywall")
    }

    var paywallNonContextualShowCount: Int {
        UserDefaults.standard.integer(forKey: "paywall_non_contextual_show_count")
    }

    func recordPaywallShown() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "paywall_last_shown_date")
        UserDefaults.standard.set(0, forKey: "sessions_since_last_paywall")
        let current = UserDefaults.standard.integer(forKey: "paywall_non_contextual_show_count")
        UserDefaults.standard.set(current + 1, forKey: "paywall_non_contextual_show_count")
    }

    func incrementSessionsSinceLastPaywall() {
        let current = UserDefaults.standard.integer(forKey: "sessions_since_last_paywall")
        UserDefaults.standard.set(current + 1, forKey: "sessions_since_last_paywall")
    }

    var deckSortOption: DeckSortOption {
        DeckSortOption(rawValue: UserDefaults.standard.string(forKey: "deck_sort_option") ?? "") ?? .recentlyStudied
    }

    func saveDeckSortOption(_ option: DeckSortOption) {
        UserDefaults.standard.set(option.rawValue, forKey: "deck_sort_option")
    }

    func saveUserName(name: String) async throws {
        try await userManager.saveUserName(name: name)
    }
    
    func saveUserEmail(email: String) async throws {
        try await userManager.saveUserEmail(email: email)
    }
    
    func saveUserProfileImage(image: UIImage) async throws {
        try await userManager.saveUserProfileImage(image: image)
    }
    
    func saveUserFCMToken(token: String) async throws {
        try await userManager.saveUserFCMToken(token: token)
    }

    // MARK: LogManager
    
    func identifyUser(userId: String, name: String?, email: String?) {
        logManager.identifyUser(userId: userId, name: name, email: email)
    }
    
    func addUserProperties(dict: [String: Any], isHighPriority: Bool) {
        logManager.addUserProperties(dict: dict, isHighPriority: isHighPriority)
    }
    
    func deleteUserProfile() {
        logManager.deleteUserProfile()
    }
    
    func trackEvent(eventName: String, parameters: [String: Any]? = nil, type: LogType = .analytic) {
        logManager.trackEvent(eventName: eventName, parameters: parameters, type: type)
    }
    
    func trackEvent(event: AnyLoggableEvent) {
        logManager.trackEvent(event: event)
    }

    func trackEvent(event: LoggableEvent) {
        logManager.trackEvent(event: event)
    }
    
    func trackScreenEvent(event: LoggableEvent) {
        logManager.trackEvent(event: event)
    }

    // MARK: PushManager

    func requestPushAuthorization() async throws -> Bool {
        try await pushManager.requestAuthorization()
    }

    func canRequestPushAuthorization() async -> Bool {
        await pushManager.canRequestAuthorization()
    }

    func schedulePushNotificationsForTheNextWeek(dueCount: Int, stillLearningCount: Int) {
        pushManager.schedulePushNotificationsForTheNextWeek(dueCount: dueCount, stillLearningCount: stillLearningCount)
    }

    var isReminderEnabled: Bool {
        pushManager.isReminderEnabled
    }

    var reminderHour: Int {
        pushManager.reminderHour
    }

    var reminderMinute: Int {
        pushManager.reminderMinute
    }

    func setReminderEnabled(_ enabled: Bool) async throws {
        try await pushManager.setReminderEnabled(enabled)
    }

    func setReminderTime(hour: Int, minute: Int) {
        pushManager.setReminderTime(hour: hour, minute: minute)
    }
    
    // MARK: ABTestManager

    var activeTests: ActiveABTests {
        abTestManager.activeTests
    }

    var freeTierDeckLimit: Int {
        5
    }

    var homePracticeLayout: HomePracticeLayoutOption {
        abTestManager.activeTests.homePracticeLayout
    }

    func override(updateTests: ActiveABTests) throws {
        try abTestManager.override(updateTests: updateTests)
    }
    
    // MARK: PurchaseManager
    
    var entitlements: [PurchasedEntitlement] {
        purchaseManager.entitlements
    }
    
    var isPremium: Bool {
        entitlements.hasActiveEntitlement
    }
    
    func getProducts(productIds: [String]) async throws -> [AnyProduct] {
        try await purchaseManager.getProducts(productIds: productIds)
    }
    
    func restorePurchase() async throws -> [PurchasedEntitlement] {
        let entitlements = try await purchaseManager.restorePurchase()
        await syncSubscriptionStatus()
        return entitlements
    }
    
    func purchaseProduct(productId: String) async throws -> [PurchasedEntitlement] {
        try await purchaseManager.purchaseProduct(productId: productId)
    }
    
    func updateProfileAttributes(attributes: PurchaseProfileAttributes) async throws {
        try await purchaseManager.updateProfileAttributes(attributes: attributes)
    }
    
    // MARK: Haptics
    
    func prepareHaptic(option: HapticOption) {
        hapticManager.prepareHaptic(option: option)
    }
    
    func prepareHaptics(options: [HapticOption]) {
        hapticManager.prepareHaptics(options: options)
    }
        
    func playHaptic(option: HapticOption) {
        hapticManager.playHaptic(option: option)
    }
    
    func playHaptics(options: [HapticOption]) {
        hapticManager.playHaptics(options: options)
    }
    
    func tearDownHaptic(option: HapticOption) {
        hapticManager.tearDownHaptic(option: option)
    }
    
    func tearDownHaptics(options: [HapticOption]) {
        hapticManager.tearDownHaptics(options: options)
    }
    
    func tearDownAllHaptics() {
        hapticManager.tearDownAllHaptics()
    }
    
    // MARK: Sound Effects

    func prepareSoundEffect(sound: SoundEffectFile, simultaneousPlayers: Int = 1) {
        soundEffectManager.prepareSoundEffect(url: sound.url, simultaneousPlayers: simultaneousPlayers, volume: 1)
    }

    func tearDownSoundEffect(sound: SoundEffectFile) {
        soundEffectManager.tearDownSoundEffect(url: sound.url)
    }

    func playSoundEffect(sound: SoundEffectFile) {
        soundEffectManager.playSoundEffect(url: sound.url)
    }

    // MARK: FlashcardManager

    var decks: [DeckModel] {
        flashcardManager.decks
    }

    func loadDecks() {
        flashcardManager.loadDecks()
    }

    func getDeck(id: String) -> DeckModel? {
        flashcardManager.getDeck(id: id)
    }

    func createDeck(name: String, color: DeckColor = .blue, imageUrl: String? = nil, sourceText: String) throws {
        let deck = try flashcardManager.createDeck(name: name, color: color, imageUrl: imageUrl, sourceText: sourceText)
        spotlightManager.indexDeck(deck)
    }

    func createDeck(name: String, color: DeckColor = .blue, imageUrl: String? = nil, sourceText: String, flashcards: [FlashcardModel]) throws {
        let deck = try flashcardManager.createDeck(name: name, color: color, imageUrl: imageUrl, sourceText: sourceText, flashcards: flashcards)
        spotlightManager.indexDeck(deck)
    }

    func updateDeck(_ deck: DeckModel) throws {
        try flashcardManager.updateDeck(deck)
        spotlightManager.indexDeck(deck)
    }

    func deleteDeck(id: String) throws {
        try flashcardManager.deleteDeck(id: id)
        spotlightManager.removeDeck(id: id)
        // The deck is already gone, so a failure here must not fail the deck delete.
        // QuizManager logs the failure, and the next sign-in sweeps the leftover quizzes.
        try? quizManager.deleteQuizzes(deckId: id)
    }

    func addFlashcard(question: String, answer: String, toDeckId: String) throws {
        try flashcardManager.addFlashcard(question: question, answer: answer, toDeckId: toDeckId)
    }

    func deleteFlashcard(id: String, fromDeckId: String) throws {
        try flashcardManager.deleteFlashcard(id: id, fromDeckId: fromDeckId)
    }

    func saveDeckImage(data: Data) throws -> String {
        try flashcardManager.saveDeckImage(data: data)
    }

    func migrateDecks(_ decksToMigrate: [DeckModel]) {
        flashcardManager.migrateDecks(decksToMigrate)
        quizManager.migrateQuizzes(deckIds: Set(decksToMigrate.map(\.deckId)))
    }

    // MARK: QuizManager

    func quizzes(forDeckId deckId: String) -> [QuizModel] {
        quizManager.quizzes(forDeckId: deckId)
    }

    @discardableResult
    func createQuiz(deckId: String, title: String, questions: [QuizQuestionModel]) throws -> QuizModel {
        try quizManager.createQuiz(deckId: deckId, title: title, questions: questions)
    }

    @discardableResult
    func recordQuizAttempt(quizId: String, score: Int, total: Int) throws -> QuizModel {
        try quizManager.recordAttempt(quizId: quizId, score: score, total: total)
    }

    /// Brings the cards behind missed questions forward to now, so they come up in the next review.
    /// Returns how many of the deck's cards cover the missed questions and are ready to review.
    func reviewCardsSooner(forMissedQuestions questions: [QuizQuestionModel], deckId: String) throws -> Int {
        guard let deck = getDeck(id: deckId) else { return 0 }
        let cardIds = QuizCardMatcher.cardIds(for: questions, in: deck.flashcards)
        return try flashcardManager.makeCardsDue(ids: cardIds, inDeckId: deckId)
    }

    func deleteQuiz(id: String) throws {
        try quizManager.deleteQuiz(id: id)
    }

    // MARK: StreakManager

    var currentStreakData: CurrentStreakData {
        streakManager.currentStreakData
    }

    func addStreakEvent(metadata: [String: GamificationDictionaryValue] = [:]) async throws -> StreakEvent {
        try await streakManager.addStreakEvent(metadata: metadata)
    }

    func recalculateStreak() {
        streakManager.recalculateStreak()
    }

    // MARK: FlashcardGenerationManager

    var generationAvailability: GenerationAvailability {
        flashcardGenerationManager.generationAvailability
    }

    func prewarmGeneration() {
        flashcardGenerationManager.prewarmGeneration()
    }

    func generateFlashcards(from text: String, count: Int, avoiding existingQuestions: [String]) -> AsyncThrowingStream<GenerationEvent, Error> {
        flashcardGenerationManager.generateFlashcards(from: text, count: count, avoiding: existingQuestions)
    }

    func extractPDFText(from url: URL) async throws -> (text: String, pageCount: Int) {
        try await flashcardGenerationManager.extractPDFText(from: url)
    }

    // MARK: TextScanManager

    func recognizeText(in pages: [Data]) async throws -> String {
        try await textScanManager.recognizeText(in: pages)
    }

    // MARK: CardFileManager

    func readCards(from url: URL) async throws -> ImportedCards {
        try await cardFileManager.readCards(from: url)
    }

    func exportFile(for deck: DeckModel, format: CardExportFormat) throws -> URL {
        try cardFileManager.exportFile(for: deck, format: format)
    }

    // MARK: SpotlightManager

    func parseSpotlightIdentifier(_ identifier: String) -> (type: String, id: String)? {
        spotlightManager.parseSpotlightIdentifier(identifier)
    }

    // MARK: SHARED

    private func syncSubscriptionStatus() async {
        let activeEntitlement = purchaseManager.entitlements.first(where: { $0.isActive })
        let isPremium = activeEntitlement != nil
        let activeSubscription = activeEntitlement?.productId
        try? await userManager.saveSubscriptionStatus(isPremium: isPremium, activeSubscription: activeSubscription)
    }

    func logIn(user: UserAuthInfo, isNewUser: Bool) async throws {
        // Run all logins in parallel
        async let userLogin: Void = userManager.logIn(auth: user, isNewUser: isNewUser)
        async let purchaseLogin: ([PurchasedEntitlement]) = purchaseManager.logIn(
            userId: user.uid,
            userAttributes: PurchaseProfileAttributes(
                email: user.email,
                mixpanelDistinctId: Constants.mixpanelDistinctId,
                firebaseAppInstanceId: Constants.firebaseAnalyticsAppInstanceID
            )
        )
        async let flashcardLogin: Void = logInDecksThenQuizzes(userId: user.uid)
        async let streakLogin: Void = streakManager.logIn(userId: user.uid)

        let (_, _, _, _) = await (try userLogin, try purchaseLogin, try flashcardLogin, try streakLogin)

        // Add user properties
        logManager.addUserProperties(dict: Utilities.eventParameters, isHighPriority: false)

        // Sync subscription status to Firestore
        await syncSubscriptionStatus()

        // Index all content for Spotlight search
        spotlightManager.indexAllContent(decks: flashcardManager.decks)
    }

    /// Quizzes sync after decks (ADR 0003): the quiz sign-in removes quizzes whose deck
    /// no longer exists, which is only safe once the deck list came from remote.
    private func logInDecksThenQuizzes(userId: String) async throws {
        try await flashcardManager.logIn(userId: userId)
        await quizManager.logIn(userId: userId, existingDeckIds: flashcardManager.trustedDeckIds)
    }

    func signOut() async throws {
        try authManager.signOut()
        try await purchaseManager.logOut()
        userManager.signOut()
        flashcardManager.signOut()
        quizManager.signOut()
        streakManager.logOut()
        spotlightManager.removeAllItems()
    }
    
    func deleteAccount() async throws {
        guard let auth else {
            throw AppError("Auth not found.")
        }
        
        var option: SignInOption = .anonymous
        if auth.authProviders.contains(.apple) {
            option = .apple
        } else if auth.authProviders.contains(.google), let clientId = Constants.firebaseAppClientId {
            option = .google(GIDClientID: clientId)
        }
        
        // Delete auth
        try await authManager.deleteAccountWithReauthentication(option: option, revokeToken: false) {
            // Delete all Firestore data within this closure
            // so it completes before auth is revoked.
            // Once auth is revoked, security rules block Firestore access.
            try await userManager.deleteCurrentUser()
            try await flashcardManager.deleteAllDecks()
            try await quizManager.deleteAllQuizzes()
        }

        // Log out managers with active listeners
        flashcardManager.signOut()
        quizManager.signOut()
        streakManager.logOut()
        spotlightManager.removeAllItems()

        // Delete Purchases (RevenueCat)
        try await purchaseManager.logOut()

        // Delete logs (Mixpanel)
        logManager.deleteUserProfile()
    }

    // MARK: QuizGenerationManager

    var quizGenerationAvailability: GenerationAvailability {
        quizGenerationManager.generationAvailability
    }

    func prewarmQuizGeneration() {
        quizGenerationManager.prewarmGeneration()
    }

    /// Whether the deck has enough source text for a quiz (at least 1,500 characters).
    func canMakeQuiz(sourceLength: Int) -> Bool {
        QuizQuestionCount.canMakeQuiz(sourceLength: sourceLength)
    }

    /// The fewest questions a quiz may have.
    var minQuizQuestionCount: Int {
        QuizQuestionCount.minimum
    }

    /// The fewest characters of source text a deck needs for a quiz.
    var minQuizSourceLength: Int {
        QuizQuestionCount.minimumSourceLength
    }

    /// The most questions a quiz on this source may have: `clamp(sourceLength / 300, 5, 20)`.
    func maxQuizQuestionCount(sourceLength: Int) -> Int {
        QuizQuestionCount.maximum(sourceLength: sourceLength)
    }

    /// The question count a new quiz starts at: `min(10, max)`.
    func defaultQuizQuestionCount(sourceLength: Int) -> Int {
        QuizQuestionCount.defaultCount(sourceLength: sourceLength)
    }

    /// Generates a quiz from the deck's source text, avoiding its other quizzes' questions, then saves it.
    /// Nothing is saved when generation fails or the task is cancelled.
    /// - Throws: `QuizGenerationError`, or the error from saving.
    func generateQuiz(
        for deck: DeckModel,
        questionCount: Int,
        onProgress: @escaping @MainActor (QuizGenerationProgress) -> Void
    ) async throws -> QuizModel {
        let existingQuestions = quizManager.quizzes(forDeckId: deck.deckId)
            .reversed()
            .flatMap(\.questions)
            .map(\.question)
        let generated = try await quizGenerationManager.generateQuiz(
            from: deck.sourceText,
            deckName: deck.name,
            count: questionCount,
            avoiding: existingQuestions,
            onProgress: onProgress
        )
        do {
            try Task.checkCancellation()
        } catch {
            throw QuizGenerationError.generation(.cancelled)
        }
        return try quizManager.createQuiz(deckId: deck.deckId, title: generated.title, questions: generated.questions)
    }

    // MARK: Study reminders

    /// Rebuilds the next week of reminders from the learner's current cards: learned cards that
    /// are due, and cards still being learned, across all decks (the same counts Home uses).
    func rescheduleStudyReminders() {
        let flashcards = flashcardManager.decks.flatMap(\.flashcards)
        pushManager.schedulePushNotificationsForTheNextWeek(
            dueCount: flashcards.filter(\.isDue).count,
            stillLearningCount: flashcards.filter { !$0.isLearned }.count
        )
    }
}
