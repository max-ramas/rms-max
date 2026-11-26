// SPDX-License-Identifier: AGPL-3.0-only
// Copyright (C) 2026 Maksim Ramzaev. Part of RMS MAKS; see LICENSE.

import Foundation

/// Local search over names and phone numbers.
public enum SearchMatch {
    /// Case and diacritics do not matter («алена» finds «Алёна»).
    public static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "ru_RU"))
            .replacingOccurrences(of: "ё", with: "е")
    }

    /// Every word of the query must occur in one of the fields, in any order.
    public static func matches(_ query: String, in fields: [String?]) -> Bool {
        let words = fold(query).split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return true }
        let haystack = fold(fields.compactMap { $0 }.joined(separator: " "))
        return words.allSatisfy { haystack.contains($0) }
    }

    /// A query that looks like a number («8 (900) 123», «+7900…») matched against a stored phone.
    public static func phoneMatches(_ query: String, phone: String?) -> Bool {
        guard let phone, query.allSatisfy({ $0.isNumber || " +-()".contains($0) }) else { return false }
        var q = query.filter(\.isNumber)
        guard q.count >= 3 else { return false }
        let stored = phone.filter(\.isNumber)
        if stored.contains(q) { return true }
        guard q.hasPrefix("8") else { return false }
        q = "7" + q.dropFirst()
        return stored.hasPrefix(q)
    }

    /// The form the server expects: «+», country code, number. Russian «8…» and bare 10 digits become «+7…».
    public static func internationalPhone(_ input: String) -> String? {
        var d = input.filter(\.isNumber)
        let hasPlus = input.trimmingCharacters(in: .whitespaces).hasPrefix("+")
        if !hasPlus, d.count == 11, d.hasPrefix("8") { d = "7" + d.dropFirst() }
        if !hasPlus, d.count == 10 { d = "7" + d }
        return d.count >= 11 ? "+" + d : nil
    }
}

public extension AppStore {
    func contactMatches(_ c: MaxContact, query: String) -> Bool {
        SearchMatch.matches(query, in: [c.name, c.profileName]) || SearchMatch.phoneMatches(query, phone: c.phone)
    }

    func chatMatches(_ chat: MaxChat, query: String) -> Bool {
        if SearchMatch.matches(query, in: [resolvedChatTitle(chat)]) { return true }
        if let peer = dialogPeerId(for: chat), let c = contacts[peer], contactMatches(c, query: query) { return true }
        return SearchMatch.matches(query, in: [chat.lastMessage?.displayText ?? ""])
    }

    /// Address book entries found by the query that have no chat in the list yet.
    func contactsWithoutChat(matching query: String) -> [MaxContact] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, let me = currentAccount?.userId else { return [] }
        let withChat = Set(chats.compactMap { dialogPeerId(for: $0) })
        return contacts.values
            .filter { $0.isInContacts == true && $0.id != me && !withChat.contains($0.id) && contactMatches($0, query: q) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
