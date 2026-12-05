package com.nuvio.app.features.trakt

import java.security.SecureRandom

private val traktSecureRandom = SecureRandom()

internal actual fun traktOAuthRandomBytes(size: Int): ByteArray =
    ByteArray(size).also(traktSecureRandom::nextBytes)
