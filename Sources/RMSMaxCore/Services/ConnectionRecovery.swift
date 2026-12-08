// SPDX-License-Identifier: AGPL-3.0-only
// Copyright (C) 2026 Maksim Ramzaev. Part of RMS MAKS; see LICENSE.

import Foundation
import Network

/// iOS drops sockets of a suspended app without telling it. These helpers make the client notice that when the app comes back
/// and let a send survive a dead socket: reconnect right away, then repeat the request once.
extension AppStore {
    /// Errors that mean "the socket is gone", as opposed to a refusal from the server.
    nonisolated static func isConnectionError(_ error: Error) -> Bool {
        if let e = error as? MaxTransportError {
            switch e {
            case .connectionClosed, .connectionFailed, .sendFailed, .notConnected: return true
            default: return false
            }
        }
        if let e = error as? NWError {
            if case .posix(let code) = e { return [.ENOTCONN, .ECONNRESET, .ECONNABORTED, .EPIPE, .ETIMEDOUT, .ENETDOWN, .ENETUNREACH].contains(code) }
            return true
        }
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain { return [NSURLErrorNetworkConnectionLost, NSURLErrorNotConnectedToInternet, NSURLErrorTimedOut, NSURLErrorCannotConnectToHost].contains(ns.code) }
        return ns.domain == NSPOSIXErrorDomain && [57, 54, 32, 50, 51, 60].contains(ns.code)
    }

    /// Drops the current (dead) connection and reconnects immediately, skipping the back-off.
    func reconnectNow() {
        isConnected = false
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempt = 0
        scheduleReconnect()
    }

    /// Waits until the account is connected again (the reconnect itself runs in `scheduleReconnect`).
    func waitUntilConnected(timeout: TimeInterval) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !isConnected, Date() < deadline {
            if reconnectTask == nil { scheduleReconnect() }
            try? await Task.sleep(nanoseconds: 300_000_000)
        }
        return isConnected
    }

    /// Runs a network operation; if it fails because the socket is dead, reconnects and repeats it once.
    func withReconnectRetry<T>(_ op: () async throws -> T) async throws -> T {
        do {
            if !isConnected { _ = await waitUntilConnected(timeout: 12) }
            return try await op()
        } catch where Self.isConnectionError(error) {
            ProtocolLog.add("send hit a dead socket (\(error.localizedDescription)): reconnecting and retrying once")
            reconnectNow()
            guard await waitUntilConnected(timeout: 15) else { throw error }
            return try await op()
        }
    }

    /// The Mac woke up: the old socket is almost certainly dead, so reconnect without probing it.
    public func systemDidWake() {
        guard authStep == .authenticated, currentAccount != nil else { return }
        ProtocolLog.add("woke from sleep: reconnecting")
        reconnectNow()
    }

    /// Called when the app returns to the foreground: checks that the socket survived the background and reconnects if not.
    public func appBecameActive() async {
        defer { Task { await self.markOpenChatRead() } }
        guard authStep == .authenticated, currentAccount != nil else { return }
        guard isConnected else { reconnectNow(); return }
        do {
            _ = try await client.sendAndWait(opcode: 1, payload: .object(["interactive": .bool(true)]))
        } catch MaxTransportError.apiError {
            // the server answered: the connection is alive
        } catch {
            ProtocolLog.add("foreground check failed (\(error.localizedDescription)): reconnecting")
            reconnectNow()
        }
    }
}
