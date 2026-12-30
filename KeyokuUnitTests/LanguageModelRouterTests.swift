//
//  LanguageModelRouterTests.swift
//  KeyokuUnitTests
//

// Tests for which Private Cloud Compute failures move a run to the on-device model.

import Testing
@testable import Keyoku
import FoundationModels

@Suite("LanguageModelRouter — Falling back")
@MainActor
struct LanguageModelRouterFallbackTests {

    @Test("Server timeouts and rate limits fall back to the on-device model")
    func serverFailures() {
        #expect(LanguageModelRouter.isCloudFailure(LanguageModelError.timeout(.init(debugDescription: ""))))
        #expect(LanguageModelRouter.isCloudFailure(LanguageModelError.rateLimited(.init(resetDate: nil, debugDescription: ""))))
    }

    @Test("Content the model won't handle isn't retried on another model")
    func contentFailures() {
        #expect(!LanguageModelRouter.isCloudFailure(LanguageModelError.guardrailViolation(.init(debugDescription: ""))))
        #expect(!LanguageModelRouter.isCloudFailure(CancellationError()))
    }
}
