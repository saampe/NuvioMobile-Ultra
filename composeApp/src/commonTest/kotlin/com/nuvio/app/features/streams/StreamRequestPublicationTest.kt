package com.nuvio.app.features.streams

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class StreamRequestPublicationTest {
    @Test
    fun rejectsLateGroupsEvenIfSameProviderAndSameContentAreReloaded() {
        val old = Any()
        val current = Any()
        val token = "series::episode:1:2::1::2::false"

        assertFalse(mayPublishStreamRequest(old, current, token, setOf(token)))
        assertTrue(mayPublishStreamRequest(current, current, token, setOf(token)))
    }

    @Test
    fun rejectsWrongEpisodeButAllowsManualPrefetchReuse() {
        val generation = Any()
        val automatic = "series::episode:1:1::1::1::false"
        val manual = "series::episode:1:1::1::1::true"
        val expected = setOf(automatic, manual)

        assertTrue(mayPublishStreamRequest(generation, generation, automatic, expected))
        assertTrue(mayPublishStreamRequest(generation, generation, manual, expected))
        assertFalse(mayPublishStreamRequest(generation, generation, "series::episode:1:2::1::2::false", expected))
        assertFalse(mayPublishStreamRequest(generation, generation, null, expected))
    }
}
