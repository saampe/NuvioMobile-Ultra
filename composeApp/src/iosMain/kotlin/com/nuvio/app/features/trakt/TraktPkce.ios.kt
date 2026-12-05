package com.nuvio.app.features.trakt

import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.refTo
import platform.Security.SecRandomCopyBytes
import platform.Security.errSecSuccess
import platform.Security.kSecRandomDefault

@OptIn(ExperimentalForeignApi::class)
internal actual fun traktOAuthRandomBytes(size: Int): ByteArray = ByteArray(size).also { bytes ->
    check(SecRandomCopyBytes(kSecRandomDefault, size.toULong(), bytes.refTo(0)) == errSecSuccess)
}
