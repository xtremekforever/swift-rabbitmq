import AMQPClient
import Logging
import NIOCore

extension Connection {
    func performPublish(
        _ configuration: PublisherConfiguration, _ buffer: ByteBuffer, routingKey: String = ""
    ) async throws -> AMQPResponse.Channel.Basic.Published {
        return try await performCachedPublish(
            self, configuration, nil, buffer, routingKey: routingKey, logger: logger
        )
    }
}

func performCachedPublish(
    _ connection: Connection,
    _ configuration: PublisherConfiguration,
    _ cache: PublishChannelCache?,
    _ buffer: ByteBuffer,
    routingKey: String,
    logger: Logger
) async throws -> AMQPResponse.Channel.Basic.Published {
    if let cache, let channel = cache.readyChannel() {
        return try await channel.publish(
            buffer,
            configuration.exchangeName,
            routingKey,
            configuration.publisherOptions,
            logger
        )
    }

    guard let channel = try await connection.getChannel() else {
        throw AMQPConnectionError.connectionClosed(replyCode: nil, replyText: nil)
    }

    let needsDeclare = cache?.storeAndNeedsDeclare(channel) ?? true
    if needsDeclare {
        try await channel.exchangeDeclare(configuration.exchangeName, configuration.exchangeOptions, logger)
        cache?.markDeclared()
    }

    return try await channel.publish(
        buffer,
        configuration.exchangeName,
        routingKey,
        configuration.publisherOptions,
        logger
    )
}
