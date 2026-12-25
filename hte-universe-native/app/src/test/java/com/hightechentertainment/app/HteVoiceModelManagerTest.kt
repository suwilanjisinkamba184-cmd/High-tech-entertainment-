package com.hightechentertainment.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.nio.file.Files

class HteVoiceModelManagerTest {
    @Test
    fun resolvesNestedModelEntriesInsideTheInstallDirectory() {
        val root = Files.createTempDirectory("hte-voice-models").toFile()
        try {
            val target = resolveSafeArchiveTarget(root, "models/encoder.onnx")
            assertEquals(File(root, "models/encoder.onnx").canonicalPath, target.canonicalPath)
            assertTrue(target.canonicalPath.startsWith(root.canonicalPath + File.separator))
        } finally {
            root.deleteRecursively()
        }
    }

    @Test
    fun rejectsParentTraversalAndAbsoluteArchiveEntries() {
        val root = Files.createTempDirectory("hte-voice-models").toFile()
        try {
            assertRejected(root, "../escape.onnx")
            assertRejected(root, "models/../../escape.onnx")
            assertRejected(root, "/tmp/escape.onnx")
            assertRejected(root, """C:\temp\escape.onnx""")
        } finally {
            root.deleteRecursively()
        }
    }

    private fun assertRejected(root: File, entryName: String) {
        var rejected = false
        try {
            resolveSafeArchiveTarget(root, entryName)
        } catch (_: IllegalStateException) {
            rejected = true
        }
        assertTrue("Expected unsafe archive entry to be rejected: $entryName", rejected)
    }
}
