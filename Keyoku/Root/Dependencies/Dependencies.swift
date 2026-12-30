//
//  Dependencies.swift
//  Keyoku
//
//  
//
import SwiftUI
import SwiftfulRouting

@MainActor
struct Dependencies {
    let container: DependencyContainer

    static let streakConfiguration = StreakConfiguration(
        streakKey: Constants.streakKey,
        eventsRequiredPerDay: 1,
        useServerCalculation: false,
        leewayHours: 0,
        freezeBehavior: .autoConsumeFreezes
    )

    // swiftlint:disable:next function_body_length
    init(config: BuildConfiguration) {
        let authManager: AuthManager
        let userManager: UserManager
        let abTestManager: ABTestManager
        let purchaseManager: PurchaseManager
        let appState: AppState
        let logManager: LogManager
        let pushManager: PushManager
        let hapticManager: HapticManager
        let soundEffectManager: SoundEffectManager
        let flashcardManager: FlashcardManager
        let quizManager: QuizManager
        let spotlightManager: SpotlightManager
        let streakManager: StreakManager
        let flashcardGenerationManager: FlashcardGenerationManager

        switch config {
        case .mock(isSignedIn: let isSignedIn):
            logManager = LogManager(services: [
                ConsoleService(printParameters: false)
            ])
            authManager = AuthManager(service: MockAuthService(user: isSignedIn ? .mock() : nil), logger: logManager)
            userManager = UserManager(services: MockUserServices(user: isSignedIn ? .mock : nil), logManager: logManager)
            
            // Note: configure AB tests for UI tests here
            //
            // let isInTest = ProcessInfo.processInfo.arguments.contains("SOMETEST")
            let abTestService = MockABTestService(
                boolTest: nil,
                enumTest: nil
            )
            abTestManager = ABTestManager(service: abTestService, logManager: logManager)
            purchaseManager = PurchaseManager(service: MockPurchaseService(), logger: logManager)
            appState = AppState(startingModuleId: isSignedIn ? Constants.tabbarModuleId : Constants.onboardingModuleId)
            hapticManager = HapticManager(logger: logManager)
            flashcardManager = FlashcardManager(services: MockFlashcardServices(), logManager: logManager, onDecksChanged: WidgetDataBridge.update)
            quizManager = QuizManager(services: MockQuizServices(quizzes: isSignedIn ? [QuizModel.mock] : []), logManager: logManager)
            streakManager = StreakManager(services: MockStreakServices(), configuration: Dependencies.streakConfiguration, logger: logManager)
            flashcardGenerationManager = FlashcardGenerationManager(
                service: MockFlashcardGenerationService(delayPerCard: .milliseconds(300)),
                logManager: logManager
            )
        case .dev:
            logManager = LogManager(services: [
                ConsoleService(printParameters: true),
                FirebaseAnalyticsService(),
                MixpanelService(token: Keys.mixpanelToken),
                FirebaseCrashlyticsService()
            ])
            authManager = AuthManager(service: FirebaseAuthService(), logger: logManager)
            userManager = UserManager(services: ProductionUserServices(), logManager: logManager)
            abTestManager = ABTestManager(service: LocalABTestService(), logManager: logManager)
            purchaseManager = PurchaseManager(
                service: RevenueCatPurchaseService(apiKey: Keys.revenueCatAPIKey),
                logger: logManager
            )
            hapticManager = HapticManager(logger: logManager)
            appState = AppState()
            flashcardManager = FlashcardManager(services: ProductionFlashcardServices(), imageUploadService: FirebaseImageUploadService(), logManager: logManager, onDecksChanged: WidgetDataBridge.update)
            quizManager = QuizManager(services: ProductionQuizServices(), logManager: logManager)
            streakManager = StreakManager(services: ProdStreakServices(), configuration: Dependencies.streakConfiguration, logger: logManager)
            flashcardGenerationManager = FlashcardGenerationManager(service: ProdFlashcardGenerationService(), logManager: logManager)
        case .prod:
            logManager = LogManager(services: [
                FirebaseAnalyticsService(),
                MixpanelService(token: Keys.mixpanelToken),
                FirebaseCrashlyticsService()
            ])
            authManager = AuthManager(service: FirebaseAuthService(), logger: logManager)
            userManager = UserManager(services: ProductionUserServices(), logManager: logManager)

            abTestManager = ABTestManager(service: FirebaseABTestService(), logManager: logManager)
            purchaseManager = PurchaseManager(
                service: RevenueCatPurchaseService(apiKey: Keys.revenueCatAPIKey),
                logger: logManager
            )
            hapticManager = HapticManager(logger: logManager)
            appState = AppState()
            flashcardManager = FlashcardManager(services: ProductionFlashcardServices(), imageUploadService: FirebaseImageUploadService(), logManager: logManager, onDecksChanged: WidgetDataBridge.update)
            quizManager = QuizManager(services: ProductionQuizServices(), logManager: logManager)
            streakManager = StreakManager(services: ProdStreakServices(), configuration: Dependencies.streakConfiguration, logger: logManager)
            flashcardGenerationManager = FlashcardGenerationManager(service: ProdFlashcardGenerationService(), logManager: logManager)
        }
        pushManager = PushManager(logManager: logManager)
        soundEffectManager = SoundEffectManager(logger: logManager)
        spotlightManager = SpotlightManager(logManager: logManager)
        let quizGenerationService: QuizGenerationService
        if case .mock = config {
            quizGenerationService = MockQuizGenerationService(delayPerQuestion: .milliseconds(300))
        } else {
            quizGenerationService = ProdQuizGenerationService()
        }
        let quizGenerationManager = QuizGenerationManager(service: quizGenerationService, logManager: logManager)
        let cardFileManager = CardFileManager(logManager: logManager)
        let textScanManager = TextScanManager(service: ProdTextScanService(), logManager: logManager)
        
        let container = DependencyContainer()
        container.register(AuthManager.self, service: authManager)
        container.register(UserManager.self, service: userManager)
        container.register(LogManager.self, service: logManager)
        container.register(ABTestManager.self, service: abTestManager)
        container.register(PurchaseManager.self, service: purchaseManager)
        container.register(AppState.self, service: appState)
        container.register(PushManager.self, service: pushManager)
        container.register(HapticManager.self, service: hapticManager)
        container.register(SoundEffectManager.self, service: soundEffectManager)
        container.register(FlashcardManager.self, service: flashcardManager)
        container.register(QuizManager.self, service: quizManager)

        container.register(SpotlightManager.self, service: spotlightManager)
        container.register(StreakManager.self, key: Dependencies.streakConfiguration.streakKey, service: streakManager)
        container.register(FlashcardGenerationManager.self, service: flashcardGenerationManager)
        container.register(QuizGenerationManager.self, service: quizGenerationManager)
        container.register(TextScanManager.self, service: textScanManager)
        container.register(CardFileManager.self, service: cardFileManager)

        self.container = container
        
        SwiftfulRoutingLogger.enableLogging(logger: logManager)
    }
}

@MainActor
class DevPreview {
    static let shared = DevPreview()
    
    func container() -> DependencyContainer {
        let container = DependencyContainer()
        container.register(AuthManager.self, service: authManager)
        container.register(UserManager.self, service: userManager)
        container.register(LogManager.self, service: logManager)
        container.register(ABTestManager.self, service: abTestManager)
        container.register(PurchaseManager.self, service: purchaseManager)
        container.register(AppState.self, service: appState)
        container.register(PushManager.self, service: pushManager)
        container.register(SoundEffectManager.self, service: soundEffectManager)
        container.register(HapticManager.self, service: hapticManager)
        container.register(FlashcardManager.self, service: flashcardManager)
        container.register(QuizManager.self, service: quizManager)

        container.register(SpotlightManager.self, service: spotlightManager)
        container.register(StreakManager.self, key: Dependencies.streakConfiguration.streakKey, service: streakManager)
        container.register(FlashcardGenerationManager.self, service: flashcardGenerationManager)
        container.register(QuizGenerationManager.self, service: quizGenerationManager)
        container.register(TextScanManager.self, service: textScanManager)
        container.register(CardFileManager.self, service: cardFileManager)
        return container
    }
    
    let authManager: AuthManager
    let userManager: UserManager
    let logManager: LogManager
    let abTestManager: ABTestManager
    let purchaseManager: PurchaseManager
    let appState: AppState
    let pushManager: PushManager
    let hapticManager: HapticManager
    let soundEffectManager: SoundEffectManager
    let flashcardManager: FlashcardManager
    let quizManager: QuizManager
    let spotlightManager: SpotlightManager
    let streakManager: StreakManager
    let flashcardGenerationManager: FlashcardGenerationManager
    let quizGenerationManager: QuizGenerationManager
    let textScanManager: TextScanManager
    let cardFileManager = CardFileManager()

    init(isSignedIn: Bool = true) {
        self.authManager = AuthManager(service: MockAuthService(user: isSignedIn ? .mock() : nil))
        self.userManager = UserManager(services: MockUserServices(user: isSignedIn ? .mock : nil))
        self.logManager = LogManager(services: [])
        self.abTestManager = ABTestManager(service: MockABTestService())
        self.purchaseManager = PurchaseManager(service: MockPurchaseService())
        self.appState = AppState()
        self.pushManager = PushManager()
        self.hapticManager = HapticManager()
        self.soundEffectManager = SoundEffectManager()
        self.flashcardManager = FlashcardManager(services: MockFlashcardServices())
        self.quizManager = QuizManager(services: MockQuizServices(quizzes: isSignedIn ? QuizModel.mocks : []))
        self.spotlightManager = SpotlightManager()
        self.streakManager = StreakManager(services: MockStreakServices(), configuration: Dependencies.streakConfiguration, logger: nil)
        self.flashcardGenerationManager = FlashcardGenerationManager(service: MockFlashcardGenerationService())
        self.textScanManager = TextScanManager(service: MockTextScanService())
        self.quizGenerationManager = QuizGenerationManager(service: MockQuizGenerationService())
    }

}
