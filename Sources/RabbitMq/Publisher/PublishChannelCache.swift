import AMQPClient
import Foundation

/// Caches the last AMQP channel used by a `Publisher` and whether its exchange
/// has already been declared on that channel.
///
/// `exchange.declare` is a synchronous RPC. Repeating it on every publish dominates
/// CPU and latency on slow devices, so we declare once per channel lifetime.
final class PublishChannelCache: @unchecked Sendable {
    private let lock = NSLock()
    private var channel: AMQPChannel?
    private var declared = false

    func readyChannel() -> AMQPChannel? {
        lock.lock()
        defer { lock.unlock() }
        guard declared, let channel, channel.isOpen else {
            return nil
        }
        return channel
    }

    /// Track `channel` and report whether its exchange still needs declaring.
    func storeAndNeedsDeclare(_ channel: AMQPChannel) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if self.channel === channel {
            return !declared
        }
        self.channel = channel
        declared = false
        return true
    }

    func markDeclared() {
        lock.lock()
        declared = true
        lock.unlock()
    }
}
