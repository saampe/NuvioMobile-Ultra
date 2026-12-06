package com.nuvio.app.features.player

import com.nuvio.app.features.streams.AddonStreamGroup
import io.ktor.http.Url

private val incompatibleAirPlayExtensions = setOf("mkv", "avi", "flv", "webm", "mpd", "ts", "torrent", "m2ts", "wmv")

/** Already-resolved alternatives only; AVPlayer still validates track and receiver compatibility. */
internal fun selectAirPlayAlternativeUrls(
    groups: List<AddonStreamGroup>,
    addonId: String,
    logicalUrl: String,
    currentSurfaceUrl: String,
): List<String> = groups.asSequence()
    .flatMap { it.streams.asSequence() }
    // A group can contain more than one provider, so check the item itself.
    .filter { it.addonId == addonId && !it.isTorrentStream && it.clientResolve == null && it.externalUrl.isNullOrBlank() }
    .filter { it.behaviorHints.proxyHeaders?.request.isNullOrEmpty() && it.behaviorHints.proxyHeaders?.response.isNullOrEmpty() }
    .mapNotNull { item ->
        val raw = item.playableDirectUrl ?: return@mapNotNull null
        if (item.url != raw || raw == logicalUrl || raw == currentSurfaceUrl || raw.any(Char::isWhitespace)) return@mapNotNull null
        val parsed = runCatching { Url(raw) }.getOrNull() ?: return@mapNotNull null
        if (!raw.startsWith("https://", ignoreCase = true) || parsed.protocol.name != "https" ||
            parsed.host.isBlank() || parsed.user != null || parsed.password != null) return@mapNotNull null
        val path = raw.substringBefore('#').substringBefore('?').substringAfter("://").substringAfter('/', "")
        val file = path.substringAfterLast('/')
        val extension = file.substringAfterLast('.', "").lowercase()
        val filenameHintExtension = item.behaviorHints.filename?.substringAfterLast('.', "")?.lowercase()
        if (extension in incompatibleAirPlayExtensions ||
            (filenameHintExtension != null && filenameHintExtension in incompatibleAirPlayExtensions)) return@mapNotNull null
        val rank = when (extension) {
            "m3u8" -> 0
            "mp4", "mov", "m4v" -> 1
            "" -> 2 // Signed opaque endpoints can still be native video.
            else -> return@mapNotNull null
        }
        raw to rank
    }
    .distinctBy { it.first }
    .sortedBy { it.second }
    .take(3)
    .map { it.first }
    .toList()
