package com.nuvio.app.features.player

import com.nuvio.app.features.streams.AddonStreamGroup
import com.nuvio.app.features.streams.StreamBehaviorHints
import com.nuvio.app.features.streams.StreamClientResolve
import com.nuvio.app.features.streams.StreamItem
import com.nuvio.app.features.streams.StreamProxyHeaders
import kotlin.test.Test
import kotlin.test.assertEquals

class AirPlayAlternativesTest {
    @Test
    fun keepsOnlyCurrentProviderAndPrioritizesMediaShapeWithoutRewritingUrl() {
        val primary = "https://example.test/primary.mkv"
        val actual = "https://example.test/current.m3u8"
        val signedPlaylist = "https://example.test/other.M3U8?sig=A%2Fb%3D&x=two"
        val mp4 = "https://example.test/other.mp4"
        val opaque = "https://example.test/opaque?id=123"
        val overflow = "https://example.test/overflow"
        val group = group(
            item(opaque), item(mp4), item(signedPlaylist), item(overflow),
            item(primary), item(actual), item(signedPlaylist),
            item("https://example.test/wrong-provider.m3u8", addonId = "addon:other"),
        )

        assertEquals(
            listOf(signedPlaylist, mp4, opaque),
            selectAirPlayAlternativeUrls(listOf(group), provider, primary, actual),
        )
    }

    @Test
    fun excludesSourcesRequiringAnythingBeyondTheirExistingHttpsUrl() {
        val base = "https://example.test/media.m3u8"
        val variants = listOf(
            item("http://example.test/insecure.mp4"),
            item("https://user:pass@example.test/media.m3u8"),
            item("https://example.test/file.mkv"),
            item("https://example.test/opaque").copy(behaviorHints = StreamBehaviorHints(filename = "archive.mkv")),
            item(base + "?required=request").copy(behaviorHints = StreamBehaviorHints(
                proxyHeaders = StreamProxyHeaders(request = mapOf("Referer" to "https://example.test")),
            )),
            item(base + "?required=response").copy(behaviorHints = StreamBehaviorHints(
                proxyHeaders = StreamProxyHeaders(response = mapOf("Content-Type" to "video/mp4")),
            )),
            item(base + "?requires=resolver").copy(clientResolve = StreamClientResolve()),
            item(base + "?requires=p2p").copy(infoHash = "abc"),
            item(base + "?external=true").copy(externalUrl = "https://example.test/page"),
        )
        assertEquals(emptyList(), selectAirPlayAlternativeUrls(listOf(group(*variants.toTypedArray())), provider, "", ""))
    }

    private val provider = "addon:example"
    private fun item(url: String, addonId: String = provider) =
        StreamItem(name = "Example", addonName = "Provider", addonId = addonId, url = url)
    private fun group(vararg items: StreamItem) = AddonStreamGroup("Provider", provider, items.toList())
}
