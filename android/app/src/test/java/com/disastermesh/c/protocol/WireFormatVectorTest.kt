package com.disastermesh.c.protocol

import org.assertj.core.api.Assertions.assertThat
import org.junit.jupiter.api.Test

private fun hex(s: String): ByteArray = ByteArray(s.length / 2) { s.substring(it * 2, it * 2 + 2).toInt(16).toByte() }
private fun ByteArray.hex(): String = joinToString("") { "%02x".format(it) }

/**
 * Verifies this platform's MessageEnvelope against the fixed cross-platform
 * test vector in docs/WIRE_FORMAT.md (Task 1) — the iOS implementation
 * verifies the identical vector in its own test suite (Task 8).
 */
class WireFormatVectorTest {

    private val id = hex("000102030405060708090a0b0c0d0e0f")
    private val senderId = hex("101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f")
    private val payload = "hello wave".toByteArray()
    private val encoded = hex(
        "000102030405060708090a0b0c0d0e0f0007101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f" +
            "0000000000000000000000000000000000000000000000000000000000000000000a68656c6c6f2077617665",
    )

    @Test
    fun `encoding the fixed vector's fields produces the fixed vector's bytes`() {
        val envelope = MessageEnvelope(id, MessageType.DATA, 7, senderId, payload)
        assertThat(envelope.encode().hex()).isEqualTo(encoded.hex())
    }

    @Test
    fun `decoding the fixed vector's bytes produces the fixed vector's fields`() {
        val decoded = MessageEnvelope.decode(encoded)
        assertThat(decoded.id).isEqualTo(id)
        assertThat(decoded.type).isEqualTo(MessageType.DATA)
        assertThat(decoded.ttl).isEqualTo(7)
        assertThat(decoded.senderId).isEqualTo(senderId)
        assertThat(decoded.recipientId).isEqualTo(MessageEnvelope.BROADCAST)
        assertThat(decoded.payload).isEqualTo(payload)
    }
}
