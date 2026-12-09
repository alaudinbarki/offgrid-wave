package com.disastermesh.c.transport

import com.disastermesh.c.protocol.MessageEnvelope

/** Common interface every radio transport (BLE, Wi-Fi Direct, Wi-Fi Aware) implements. */
interface Transport {
    fun start()
    fun stop()
    fun send(peerId: String, envelope: MessageEnvelope)
    var onEnvelopeReceived: (MessageEnvelope) -> Unit
    var onPeerDiscovered: (peerId: String) -> Unit
}
