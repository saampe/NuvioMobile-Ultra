package com.nuvio.app.features.trakt

import com.nuvio.app.features.profiles.ProfilePinCrypto
import kotlin.io.encoding.Base64
import kotlin.io.encoding.ExperimentalEncodingApi

internal expect fun traktOAuthRandomBytes(size: Int): ByteArray

@OptIn(ExperimentalEncodingApi::class)
private fun ByteArray.base64Url(): String = Base64.UrlSafe.withPadding(Base64.PaddingOption.ABSENT).encode(this)

internal fun newTraktOAuthNonce(): String = traktOAuthRandomBytes(32).base64Url()

internal fun traktPkceChallenge(verifier: String): String {
    val digest = ProfilePinCrypto.sha256Hex(verifier)
    return ByteArray(32) { index -> digest.substring(index * 2, index * 2 + 2).toInt(16).toByte() }
        .base64Url()
}
