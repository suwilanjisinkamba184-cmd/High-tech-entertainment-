package com.hightechentertainment.app.update

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class UpdateChecksumPolicyTest {
    @Test
    fun acceptsOnlyPublishedSha256Digests() {
        assertTrue(hasValidPublishedUpdateChecksum("a".repeat(64)))
        assertTrue(hasValidPublishedUpdateChecksum("ABCDEF0123456789".repeat(4)))
        assertFalse(hasValidPublishedUpdateChecksum(null))
        assertFalse(hasValidPublishedUpdateChecksum(""))
        assertFalse(hasValidPublishedUpdateChecksum("abc123"))
        assertFalse(hasValidPublishedUpdateChecksum("g".repeat(64)))
    }
}
