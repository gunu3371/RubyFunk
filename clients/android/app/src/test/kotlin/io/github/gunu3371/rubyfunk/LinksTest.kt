package io.github.gunu3371.rubyfunk

import io.github.gunu3371.rubyfunk.kit.library.Artwork
import io.github.gunu3371.rubyfunk.kit.library.GameEntry
import io.github.gunu3371.rubyfunk.kit.security.KnownHost
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Pure JVM test of the launcher-file halves in Links.kt: the name a title saves under, and the
 * link a frontend's file hands back. Run: `./gradlew -PexcludeScreenshots :app:testDebugUnitTest`.
 */
class LinksTest {
    private val url = "rubyfunk://connect/abc?launch=steam:570"

    @Test
    fun aTitleSavesUnderANameEverySdCardTakes() {
        assertEquals("Halo Reach.rubyfunk", launcherFileName("Halo: Reach"))
        assertEquals("AC DC Live.rubyfunk", launcherFileName("AC/DC  Live?"))
        assertEquals("RubyFunk.rubyfunk", launcherFileName(" ... "))
    }

    @Test
    fun aShelfSavesOneFilePerTitleAndNoNameTwice() {
        val host = KnownHost("192.168.1.42", 9777, "Desk", "a".repeat(64), paired = true)
        fun game(id: String, title: String) = GameEntry(id, "steam", title, Artwork(null, null, null))
        val files = launcherFiles(
            host,
            listOf(
                game("steam:570", "Dota 2"),
                game("epic:dota", "DOTA 2"),
                game("steam:620", "Portal: 2"),
                GameEntry.desktop("Desktop"),
            ),
            preset = null,
        )
        assertEquals(listOf("Dota 2.rubyfunk", "DOTA 2 (2).rubyfunk", "Portal 2.rubyfunk"), files.map { it.first })
        assertTrue(files[0].second.startsWith("rubyfunk://") && files[0].second.contains("launch=steam"))
    }

    @Test
    fun theFilesFirstNonBlankLineIsTheLink() {
        assertEquals(url, launcherFileLink("$url\n"))
        assertEquals(url, launcherFileLink("﻿\r\n  $url  \r\nignored"))
        assertEquals("pf://connect/abc", launcherFileLink("pf://connect/abc"))
    }

    @Test
    fun aFileWithNoLinkOfOursYieldsNone() {
        assertNull(launcherFileLink(""))
        assertNull(launcherFileLink("https://example.com/\n$url"))
        assertNull(launcherFileLink("[Desktop Entry]"))
    }

    @Test
    fun aLinkTheRoutersWillRefuseStillReachesThemToSayWhy() {
        assertEquals("rubyfunk://pair/abc", launcherFileLink("rubyfunk://pair/abc"))
    }
}
