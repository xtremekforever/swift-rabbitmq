import AMQPClient
import Logging
import NIOCore

struct RetryingPublisher: Sendable {
    let connection: Connection
    let configuration: PublisherConfiguration
    let retryInterval: Duration
    let logger: Logger
    let channelCache: PublishChannelCache

    init(
        _ connection: Connection,
        _ configuration: PublisherConfiguration,
        _ retryInterval: Duration,
        _ channelCache: PublishChannelCache
    ) {
        self.connection = connection
        self.configuration = configuration
        self.retryInterval = retryInterval
        self.logger = connection.logger.withMetadata(["exchangeName": .string(configuration.exchangeName)])
        self.channelCache = channelCache
    }

    @discardableResult func publish(
        _ data: ByteBuffer, routingKey: String = ""
    ) async throws -> AMQPResponse.Channel.Basic.Published? {
        return try await withRetryingConnectionBody(
            connection, operationName: "publishing to exchange",
            metadata: ["exchangeName": .string(configuration.exchangeName)],
            retryInterval: retryInterval
        ) {
            let response = try await performCachedPublish(
                connection, configuration, channelCache, data, routingKey: routingKey, logger: logger
            )
            if logger.logLevel <= .trace {
                logger.trace("Published message", metadata: ["response": .string("\(response)")])
            }
            return response
        }
    }
}
