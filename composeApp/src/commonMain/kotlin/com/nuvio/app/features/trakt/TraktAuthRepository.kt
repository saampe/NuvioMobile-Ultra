package com.nuvio.app.features.trakt

import co.touchlab.kermit.Logger
import com.nuvio.app.features.addons.httpGetTextWithHeaders
import com.nuvio.app.features.addons.httpPostJsonWithHeaders
import com.nuvio.app.features.addons.httpRequestRaw
import com.nuvio.app.features.profiles.ProfileRepository
import io.ktor.http.Url
import io.ktor.http.encodeURLParameter
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import nuvio.composeapp.generated.resources.*
import org.jetbrains.compose.resources.getString
import org.jetbrains.compose.resources.StringResource
import kotlinx.coroutines.runBlocking

object TraktAuthRepository {
    private const val BASE_URL = "https://api.trakt.tv"
    private const val AUTH_BASE_URL = "https://auth.trakt.tv"
    private const val PENDING_LIFETIME_MS = 10 * 60 * 1000L
    private const val API_VERSION = "2"

    private val log = Logger.withTag("TraktAuth")
    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    }
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val refreshMutex = Mutex()
    private val callbackMutex = Mutex()
    private var pendingVerifier: String? = null

    private val _uiState = MutableStateFlow(TraktAuthUiState())
    val uiState: StateFlow<TraktAuthUiState> = _uiState.asStateFlow()

    private val _isAuthenticated = MutableStateFlow(false)
    val isAuthenticated: StateFlow<Boolean> = _isAuthenticated.asStateFlow()

    private var hasLoaded = false
    private var authState = TraktAuthState()

    fun ensureLoaded() {
        if (hasLoaded) return
        loadFromDisk()
    }

    fun onProfileChanged() {
        loadFromDisk()
    }

    fun clearLocalState() {
        hasLoaded = false
        authState = TraktAuthState()
        pendingVerifier = null
        publish()
    }

    fun snapshot(): TraktAuthUiState {
        ensureLoaded()
        return _uiState.value
    }

    fun hasRequiredCredentials(): Boolean =
        TraktConfig.CLIENT_ID.isNotBlank()

    fun onConnectRequested(): String? {
        ensureLoaded()
        if (!hasRequiredCredentials()) {
            publish(errorMessage = localizedString(Res.string.trakt_missing_credentials))
            return null
        }

        val (oauthState, verifier) = runCatching { newTraktOAuthNonce() to newTraktOAuthNonce() }
            .getOrElse {
                clearPendingAuthorization()
                publish(isLoading = false, errorMessage = localizedString(Res.string.trakt_sign_in_complete_failed))
                return null
            }
        pendingVerifier = verifier
        authState = authState.copy(
            pendingAuthorizationState = oauthState,
            pendingAuthorizationStartedAtMillis = TraktPlatformClock.nowEpochMs(),
        )
        publish(
            isLoading = false,
            statusMessage = localizedString(Res.string.trakt_complete_sign_in_browser),
            errorMessage = null,
        )

        return buildAuthorizationUrl(oauthState, verifier)
    }

    fun pendingAuthorizationUrl(): String? {
        ensureLoaded()
        val oauthState = authState.pendingAuthorizationState ?: return null
        val verifier = pendingVerifier ?: return null
        if (!isPendingAuthorizationFresh()) return null
        return buildAuthorizationUrl(oauthState, verifier)
    }

    fun onCancelAuthorization() {
        ensureLoaded()
        clearPendingAuthorization()
        persist()
        publish(isLoading = false, statusMessage = null, errorMessage = null)
    }

    fun onCancelDeviceFlow() {
        onCancelAuthorization()
    }

    fun onAuthLaunchFailed(reason: String) {
        publish(errorMessage = reason)
    }

    fun onAuthCallbackReceived(callbackUrl: String) {
        ensureLoaded()
        if (callbackUrl.substringBefore('?').substringBefore('#') != TraktConfig.REDIRECT_URI) return

        scope.launch(Dispatchers.Main.immediate) {
            callbackMutex.withLock { completeAuthorizationFromCallback(callbackUrl) }
        }
    }

    suspend fun authorizedHeaders(): Map<String, String>? {
        ensureLoaded()
        if (!authState.isAuthenticated) return null

        val hasValidToken = refreshTokenIfNeeded(force = false)
        if (!hasValidToken) return null

        val accessToken = authState.accessToken?.trim().orEmpty()
        if (accessToken.isBlank()) return null

        return mapOf(
            "trakt-api-version" to API_VERSION,
            "trakt-api-key" to TraktConfig.CLIENT_ID,
            "Authorization" to "Bearer $accessToken",
        )
    }

    suspend fun refreshUserSettings(): String? {
        ensureLoaded()
        val profileId = ProfileRepository.activeProfileId
        val headers = authorizedHeaders() ?: return null
        val accessToken = headers["Authorization"]?.removePrefix("Bearer ")
        val response = runCatching {
            httpGetTextWithHeaders(
                url = "$BASE_URL/users/settings",
                headers = headers,
            )
        }.onFailure { error ->
            if (error is CancellationException) throw error
            log.w { "Failed to fetch Trakt user settings: ${error.message}" }
        }.getOrNull() ?: return null

        val parsed = runCatching {
            json.decodeFromString<TraktUserSettingsResponse>(response)
        }.getOrNull() ?: return null

        if (authState.accessToken != accessToken || ProfileRepository.activeProfileId != profileId) return null
        authState = authState.copy(
            username = parsed.user?.username,
            userSlug = parsed.user?.ids?.slug,
        )
        persist()
        publish()
        return authState.username
    }

    fun onDisconnectRequested() {
        ensureLoaded()
        scope.launch {
            disconnect()
        }
    }

    private suspend fun completeAuthorizationFromCallback(callbackUrl: String) {
        val verifier = pendingVerifier ?: return
        val expectedState = authState.pendingAuthorizationState ?: return
        val profileId = ProfileRepository.activeProfileId
        val parsedUrl = runCatching { Url(callbackUrl) }.getOrNull() ?: return
        val callbackState = parsedUrl.parameters.getAll("state")?.singleOrNull()

        // Ignore unsolicited or stale callbacks without consuming a valid pending login.
        if (callbackState != expectedState) return
        if (!isPendingAuthorizationFresh()) {
            finishAuthorizationError(Res.string.trakt_invalid_callback_state)
            return
        }
        if (!parsedUrl.parameters["error"].isNullOrBlank()) {
            finishAuthorizationError(Res.string.trakt_authorization_denied)
            return
        }
        val code = parsedUrl.parameters.getAll("code")?.singleOrNull().orEmpty()
        if (code.isBlank()) {
            finishAuthorizationError(Res.string.trakt_missing_auth_code)
            return
        }

        publish(isLoading = true, errorMessage = null)
        exchangeAuthorizationCode(code, verifier, expectedState, profileId)
    }

    private fun finishAuthorizationError(message: StringResource) {
        clearPendingAuthorization()
        persist()
        publish(isLoading = false, statusMessage = null, errorMessage = localizedString(message))
    }

    private fun isPendingAuthorizationFresh(): Boolean {
        val startedAt = authState.pendingAuthorizationStartedAtMillis ?: return false
        return TraktPlatformClock.nowEpochMs() - startedAt in 0L..PENDING_LIFETIME_MS
    }

    private suspend fun exchangeAuthorizationCode(code: String, verifier: String, state: String, profileId: Int) {
        val body = json.encodeToString(
            TraktAuthorizationCodeRequest(
                code = code,
                codeVerifier = verifier,
                clientId = TraktConfig.CLIENT_ID,
                redirectUri = TraktConfig.REDIRECT_URI,
            ),
        )

        val response = runCatching {
            httpPostJsonWithHeaders(
                url = "$AUTH_BASE_URL/oauth/token",
                body = body,
                headers = emptyMap(),
            )
        }.onFailure { error ->
            if (error is CancellationException) throw error
            log.w { "Failed to exchange Trakt auth code: ${error.message}" }
        }.getOrNull()

        if (ProfileRepository.activeProfileId != profileId || authState.pendingAuthorizationState != state ||
            pendingVerifier != verifier
        ) return

        if (response == null) {
            finishAuthorizationError(Res.string.trakt_sign_in_complete_failed)
            return
        }

        val parsed = runCatching {
            json.decodeFromString<TraktTokenResponse>(response).takeIf { it.isValid() }
        }.getOrNull()

        if (parsed == null) {
            finishAuthorizationError(Res.string.trakt_invalid_token_response)
            return
        }

        clearPendingAuthorization()
        authState = authState.copy(
            accessToken = parsed.accessToken,
            refreshToken = parsed.refreshToken,
            tokenType = parsed.tokenType,
            createdAt = parsed.createdAt,
            expiresIn = parsed.expiresIn,
        )
        persist()
        publish(
            isLoading = false,
            statusMessage = localizedString(Res.string.trakt_connected_status),
            errorMessage = null,
        )
        refreshUserSettings()
    }

    private suspend fun disconnect() {
        clearPendingAuthorization()
        publish(isLoading = true, errorMessage = null)

        val token = authState.accessToken?.takeIf { it.isNotBlank() }
        if (!token.isNullOrBlank() && hasRequiredCredentials()) {
            val body = json.encodeToString(
                TraktRevokeRequest(
                    token = token,
                    clientId = TraktConfig.CLIENT_ID,
                ),
            )
            runCatching {
                httpPostJsonWithHeaders(
                    url = "$AUTH_BASE_URL/oauth/revoke",
                    body = body,
                    headers = emptyMap(),
                )
            }.onFailure { error ->
                if (error is CancellationException) throw error
                log.w { "Failed to revoke Trakt token: ${error.message}" }
            }
        }

        TraktCredentialSync.deleteRemote()
        authState = TraktAuthState()
        persist()
        publish(
            isLoading = false,
            statusMessage = localizedString(Res.string.trakt_disconnected_status),
            errorMessage = null,
        )
    }

    private suspend fun refreshTokenIfNeeded(force: Boolean): Boolean = refreshMutex.withLock {
        if (!hasRequiredCredentials()) return@withLock false
        val profileId = ProfileRepository.activeProfileId
        val refreshToken = authState.refreshToken?.takeIf { it.isNotBlank() }
            ?: return@withLock false

        if (!force && !isTokenExpiredOrExpiring(authState)) {
            return@withLock true
        }

        val body = json.encodeToString(
            TraktRefreshTokenRequest(
                refreshToken = refreshToken,
                clientId = TraktConfig.CLIENT_ID,
                redirectUri = TraktConfig.REDIRECT_URI,
            ),
        )

        val response = runCatching {
            httpRequestRaw(
                method = "POST",
                url = "$AUTH_BASE_URL/oauth/token",
                body = body,
                headers = mapOf(
                    "Accept" to "application/json",
                    "Content-Type" to "application/json",
                ),
            )
        }.onFailure { error ->
            if (error is CancellationException) throw error
            log.w { "Trakt token refresh transport failure: ${error.message}" }
        }.getOrNull() ?: return@withLock false

        if (ProfileRepository.activeProfileId != profileId || authState.refreshToken != refreshToken) {
            return@withLock false
        }

        when (traktTokenRefreshResponseAction(response.status, response.body)) {
            TraktTokenRefreshResponseAction.INVALIDATE -> {
                log.w { "Trakt rejected the refresh grant; clearing local credentials" }
                invalidateCredentials(profileId)
                return@withLock false
            }

            TraktTokenRefreshResponseAction.TRANSIENT_FAILURE -> {
                log.w { "Trakt token refresh failed with HTTP ${response.status}" }
                return@withLock false
            }

            TraktTokenRefreshResponseAction.ACCEPT -> Unit
        }

        val parsed = runCatching {
            json.decodeFromString<TraktTokenResponse>(response.body).takeIf { it.isValid() }
        }.getOrNull() ?: return@withLock false

        authState = authState.copy(
            accessToken = parsed.accessToken,
            refreshToken = parsed.refreshToken,
            tokenType = parsed.tokenType,
            createdAt = parsed.createdAt,
            expiresIn = parsed.expiresIn,
        )
        persist()
        publish()
        true
    }

    private suspend fun invalidateCredentials(profileId: Int) {
        clearPendingAuthorization()
        authState = TraktAuthState()
        persist()
        publish(
            isLoading = false,
            statusMessage = null,
            errorMessage = localizedString(Res.string.trakt_authorization_expired_reconnect),
        )
        TraktCredentialSync.deleteRemote(profileId)
    }

    private fun loadFromDisk() {
        hasLoaded = true
        val payload = TraktAuthStorage.loadPayload().orEmpty().trim()
        authState = if (payload.isBlank()) {
            TraktAuthState()
        } else {
            runCatching { json.decodeFromString<TraktAuthState>(payload) }
                .getOrElse {
                    log.w { "Failed to parse Trakt auth payload: ${it.message}" }
                    TraktAuthState()
                }
        }
        clearPendingAuthorization()
        publish(isLoading = false, statusMessage = null, errorMessage = null)
    }

    private fun clearPendingAuthorization() {
        pendingVerifier = null
        authState = authState.copy(
            pendingAuthorizationState = null,
            pendingAuthorizationStartedAtMillis = null,
        )
    }

    private fun publish(
        isLoading: Boolean = _uiState.value.isLoading,
        statusMessage: String? = _uiState.value.statusMessage,
        errorMessage: String? = _uiState.value.errorMessage,
    ) {
        val tokenExpiresAtMillis = authState.createdAt
            ?.let { createdAtSeconds ->
                authState.expiresIn?.let { expiresInSeconds ->
                    (createdAtSeconds + expiresInSeconds) * 1_000L
                }
            }

        val mode = when {
            authState.isAuthenticated -> TraktConnectionMode.CONNECTED
            !authState.pendingAuthorizationState.isNullOrBlank() -> TraktConnectionMode.AWAITING_APPROVAL
            else -> TraktConnectionMode.DISCONNECTED
        }

        _isAuthenticated.value = authState.isAuthenticated
        _uiState.value = TraktAuthUiState(
            mode = mode,
            credentialsConfigured = hasRequiredCredentials(),
            isLoading = isLoading,
            username = authState.username,
            tokenExpiresAtMillis = tokenExpiresAtMillis,
            pendingAuthorizationStartedAtMillis = authState.pendingAuthorizationStartedAtMillis,
            statusMessage = statusMessage,
            errorMessage = errorMessage,
        )
    }

    private fun persist() {
        TraktAuthStorage.savePayload(
            json.encodeToString(authState.copy(pendingAuthorizationState = null, pendingAuthorizationStartedAtMillis = null)),
        )
    }

    private fun buildAuthorizationUrl(state: String, verifier: String): String {
        val responseType = "code"
        val encodedClientId = TraktConfig.CLIENT_ID.encodeURLParameter()
        val encodedRedirectUri = TraktConfig.REDIRECT_URI.encodeURLParameter()
        val encodedState = state.encodeURLParameter()
        return "$AUTH_BASE_URL/oauth/authorize?response_type=$responseType&client_id=$encodedClientId" +
            "&redirect_uri=$encodedRedirectUri&state=$encodedState" +
            "&code_challenge=${traktPkceChallenge(verifier)}&code_challenge_method=S256"
    }

    private fun isTokenExpiredOrExpiring(state: TraktAuthState): Boolean {
        val createdAt = state.createdAt ?: return true
        val expiresIn = state.expiresIn ?: return true
        val expiresAtSeconds = createdAt + expiresIn
        val nowSeconds = TraktPlatformClock.nowEpochMs() / 1_000L
        return nowSeconds >= (expiresAtSeconds - 60)
    }

}

internal enum class TraktTokenRefreshResponseAction {
    ACCEPT,
    INVALIDATE,
    TRANSIENT_FAILURE,
}

internal fun traktTokenRefreshResponseAction(status: Int, body: String = ""): TraktTokenRefreshResponseAction = when {
    status in listOf(400, 401) && runCatching {
        Json.parseToJsonElement(body).jsonObject["error"]?.jsonPrimitive?.content
    }.getOrNull() == "invalid_grant" -> TraktTokenRefreshResponseAction.INVALIDATE
    status in 200..299 -> TraktTokenRefreshResponseAction.ACCEPT
    else -> TraktTokenRefreshResponseAction.TRANSIENT_FAILURE
}

@Serializable
private data class TraktAuthorizationCodeRequest(
    @SerialName("code") val code: String,
    @SerialName("code_verifier") val codeVerifier: String,
    @SerialName("client_id") val clientId: String,
    @SerialName("redirect_uri") val redirectUri: String,
    @SerialName("grant_type") val grantType: String = "authorization_code",
)

@Serializable
private data class TraktRefreshTokenRequest(
    @SerialName("refresh_token") val refreshToken: String,
    @SerialName("client_id") val clientId: String,
    @SerialName("redirect_uri") val redirectUri: String,
    @SerialName("grant_type") val grantType: String = "refresh_token",
)

@Serializable
private data class TraktRevokeRequest(
    @SerialName("token") val token: String,
    @SerialName("client_id") val clientId: String,
)

@Serializable
private data class TraktTokenResponse(
    @SerialName("access_token") val accessToken: String,
    @SerialName("refresh_token") val refreshToken: String,
    @SerialName("token_type") val tokenType: String,
    @SerialName("expires_in") val expiresIn: Int,
    @SerialName("created_at") val createdAt: Long,
) {
    fun isValid(): Boolean = accessToken.isNotBlank() && refreshToken.isNotBlank() && expiresIn > 0 && createdAt > 0
}

@Serializable
private data class TraktUserSettingsResponse(
    val user: TraktUserDto? = null,
)

@Serializable
private data class TraktUserDto(
    val username: String? = null,
    val ids: TraktUserIdsDto? = null,
)

@Serializable
private data class TraktUserIdsDto(
    val slug: String? = null,
)
    private fun localizedString(resource: StringResource): String = runBlocking { getString(resource) }
