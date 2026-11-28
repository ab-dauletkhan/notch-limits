import Foundation
import SwiftUI
import Testing
@testable import NotchLimits

@Suite("Respostas das APIs")
struct ParsingTests {
    @Test func claudeLimitsMapToWindowKinds() {
        let windows = claudeWindows([
            "limits": [
                ["kind": "session", "percent": 12.0, "resets_at": NSNull()],
                ["kind": "weekly_all", "percent": 16.0, "resets_at": "2026-11-03T01:00:00.841086+00:00"],
                [
                    "kind": "weekly_scoped",
                    "percent": 10.0,
                    "resets_at": "2026-11-03T14:00:00+00:00",
                    "scope": ["model": ["display_name": "Fable"]],
                ],
                ["kind": "weekly_scoped", "resets_at": NSNull()],   // sem percent: ignorado
            ],
        ])

        #expect(windows.map(\.kind) == [.session(hours: 5), .weekly, .weeklyModel("Fable")])
        #expect(windows.map(\.percent) == [12, 16, 10])
        #expect(windows[0].resetsAt == nil)
        #expect(windows[1].resetsAt.map { abs($0.timeIntervalSince1970 - 1_793_667_600.841) < 0.01 } == true)
        #expect(windows[2].resetsAt == Date(timeIntervalSince1970: 1_793_714_400))
    }

    /// Resposta antiga, sem o array "limits"
    @Test func claudeFallsBackToFiveHourAndSevenDay() {
        let windows = claudeWindows([
            "five_hour": NSNull(),
            "seven_day": ["utilization": 8.0, "resets_at": "2026-11-03T14:00:00+00:00"],
        ])

        #expect(windows.map(\.kind) == [.weekly])
        #expect(windows.map(\.percent) == [8])
    }

    @Test(arguments: [
        // janela da API (limit_window_seconds) ou da sessão local do Codex (window_minutes) → tipo esperado
        (["used_percent": 36.0, "limit_window_seconds": 604_800], WindowKind.weekly),
        (["used_percent": 36.0, "limit_window_seconds": 18_000], .session(hours: 5)),
        (["used_percent": 36.0, "limit_window_seconds": 172_800], .days(2)),
        (["used_percent": 36.0, "window_minutes": 300], .session(hours: 5)),
    ] as [([String: Any], WindowKind)])
    func codexWindowLengthMapsToKind(raw: [String: Any], kind: WindowKind) {
        let limit = codexWindow(raw, minutesKey: "window_minutes", secondsKey: "limit_window_seconds", resetKey: "reset_at")
        #expect(limit?.kind == kind)
        #expect(limit?.percent == 36)
    }

    @Test func codexWindowWithoutPercentIsSkipped() {
        #expect(codexWindow(["limit_window_seconds": 18_000], minutesKey: "", secondsKey: "limit_window_seconds", resetKey: "") == nil)
        #expect(codexWindow(nil, minutesKey: "", secondsKey: "", resetKey: "") == nil)
    }

    @Test func httpStatusMapsToErrors() {
        #expect(httpError(status: 200, retryAfter: nil) == nil)
        #expect(httpError(status: 401, retryAfter: nil)?.retryAfter == nil)
        #expect(httpError(status: 401, retryAfter: nil)?.errorDescription == httpError(status: 403, retryAfter: nil)?.errorDescription)
        #expect(httpError(status: 500, retryAfter: nil)?.errorDescription == "HTTP 500")
    }

    @Test func rateLimitHonorsRetryAfter() {
        #expect(httpError(status: 429, retryAfter: "222")?.retryAfter == 222)
        #expect(httpError(status: 429, retryAfter: nil)?.retryAfter == 300)
        #expect(httpError(status: 429, retryAfter: "soon")?.retryAfter == 300)
    }
}

@Suite("Logos")
struct LogoTests {
    @Test func logosParseIntoTheTwentyFourPointBox() {
        for logo in [LogoMark.claude, LogoMark.openAI] {
            let box = logo.boundingRect
            #expect(box.width > 20 && box.height > 20)
            #expect(box.minX >= -0.1 && box.minY >= -0.1 && box.maxX <= 24.1 && box.maxY <= 24.1)
        }
    }

    @Test func parserReadsMoveLineCurveAndClose() {
        let path = parseLogo("M0 0 L10 0 C10 5 5 10 0 10 Z")
        #expect(path.boundingRect == CGRect(x: 0, y: 0, width: 10, height: 10))
    }
}

@Suite("Plan label")
struct PlanTests {
    @Test func namesPlansAndSeats() {
        #expect(planLabel(subscription: "team", tier: "default_claude_max_5x") == "Team Premium 5×")
        #expect(planLabel(subscription: "team", tier: "default_raven") == "Team Standard")
        #expect(planLabel(subscription: "max", tier: "default_claude_max_20x") == "Max 20×")
        #expect(planLabel(subscription: "max", tier: nil) == "Max")
        #expect(planLabel(subscription: "pro", tier: "default_claude_ai") == "Pro")
        #expect(planLabel(subscription: "mystery", tier: "default_owl") == "mystery owl")
    }

    @Test func colorsFollowThePlanFamily() {
        #expect(Theme.plan("Team Premium 5×") != nil)
        #expect(Theme.plan("Max 20×") == Theme.plan("Max"))
        #expect(Theme.plan("Team Standard") != Theme.plan("Team Premium 5×"))
        #expect(Theme.plan("Professional") == nil)
        #expect(Theme.plan("plus") == nil)
    }
}
