import Foundation
import NIOCore

/// Resumes a `Void` continuation at most once. Safe if `resume` races with `install`,
/// including when the wait is cancelled before the NIO future completes.
final class OneShotResume: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Never>?
    private var resumed = false

    func install(_ continuation: CheckedContinuation<Void, Never>) {
        lock.lock()
        if resumed {
            lock.unlock()
            continuation.resume()
            return
        }
        self.continuation = continuation
        lock.unlock()
    }

    func resume() {
        lock.lock()
        let continuation = self.continuation
        self.continuation = nil
        let alreadyResumed = resumed
        resumed = true
        lock.unlock()
        if !alreadyResumed {
            continuation?.resume()
        }
    }
}

func waitForNIOFutureCancellable(_ future: EventLoopFuture<Void>) async {
    let signal = OneShotResume()
    await withTaskCancellationHandler {
        await withCheckedContinuation { continuation in
            signal.install(continuation)
            future.whenComplete { _ in signal.resume() }
        }
    } onCancel: {
        signal.resume()
    }
}
