//
//  AsyncLimiter.swift
//  AppDeployX
//

import Foundation

/// Lets at most `limit` tasks hold a slot at once; the others wait in FIFO order.
actor AsyncLimiter {
    private let limit: Int
    private var active = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) {
        self.limit = max(1, limit)
    }

    func acquire() async {
        if active < limit {
            active += 1
            return
        }
        // The slot is handed over directly by `release()`, so `active` stays the same.
        await withCheckedContinuation { waiters.append($0) }
    }

    func release() {
        if waiters.isEmpty {
            active = max(0, active - 1)
        } else {
            waiters.removeFirst().resume()
        }
    }
}
