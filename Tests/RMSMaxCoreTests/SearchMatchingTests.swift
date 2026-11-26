// SPDX-License-Identifier: AGPL-3.0-only
// Copyright (C) 2026 Maksim Ramzaev. Part of RMS MAKS; see LICENSE.

import XCTest
@testable import RMSMaxCore

final class SearchMatchingTests: XCTestCase {
    func testNameSearchIgnoresCaseYoAndWordOrder() {
        XCTAssertTrue(SearchMatch.matches("алена", in: ["Алёна Иванова"]))
        XCTAssertTrue(SearchMatch.matches("иван ал", in: ["Алёна Иванова"]))
        XCTAssertTrue(SearchMatch.matches("петр", in: ["Мама", "Мария Петрова"]))
        XCTAssertFalse(SearchMatch.matches("анна", in: ["Алёна Иванова"]))
    }

    func testPhoneSearchAcceptsAnyWayOfTypingTheNumber() {
        XCTAssertTrue(SearchMatch.phoneMatches("8 (900) 123", phone: "79001234567"))
        XCTAssertTrue(SearchMatch.phoneMatches("+7900", phone: "79001234567"))
        XCTAssertTrue(SearchMatch.phoneMatches("4567", phone: "79001234567"))
        XCTAssertFalse(SearchMatch.phoneMatches("Анна 79", phone: "79001234567"))
    }

    func testPhoneIsSentInInternationalForm() {
        XCTAssertEqual(SearchMatch.internationalPhone("8 900 123-45-67"), "+79001234567")
        XCTAssertEqual(SearchMatch.internationalPhone("9001234567"), "+79001234567")
        XCTAssertEqual(SearchMatch.internationalPhone("+375 29 123-45-67"), "+375291234567")
        XCTAssertNil(SearchMatch.internationalPhone("12345"))
    }

    func testBadgeCountsUnreadOutsideMutedChats() {
        func chat(_ id: Int64, _ unread: Int, mutedUntil: Int64 = 0) -> MaxChat {
            MaxChat(id: id, type: .chat, title: "", avatarURL: nil, lastEventTime: 0, newMessages: unread,
                    dontDisturbUntil: mutedUntil, participants: [:], lastMessage: nil, pinnedMessageId: nil)
        }
        XCTAssertEqual(AppStore.unreadBadge([chat(1, 2), chat(2, 5, mutedUntil: -1), chat(3, 0)]), 2)
        XCTAssertEqual(AppStore.unreadBadge([]), 0)
    }
}
