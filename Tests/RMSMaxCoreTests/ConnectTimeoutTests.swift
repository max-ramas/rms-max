// SPDX-License-Identifier: AGPL-3.0-only
// Copyright (C) 2026 Maksim Ramzaev. Part of RMS MAKS; see LICENSE.

import XCTest
@testable import RMSMaxCore

final class ConnectTimeoutTests: XCTestCase {
    func testConnectToUnreachableHostGivesUp() async {
        let started = Date()
        do {
            _ = try await MobileTLSTransport.connect(host: "10.255.255.1", port: 443, timeout: 1)
            XCTFail("connected to an unroutable address")
        } catch {}
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
    }
}
