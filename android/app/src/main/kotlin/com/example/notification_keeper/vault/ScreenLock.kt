package com.example.notification_keeper.vault

import android.app.KeyguardManager
import android.os.Build
import android.util.Log
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricManager.Authenticators.BIOMETRIC_WEAK
import androidx.biometric.BiometricManager.Authenticators.DEVICE_CREDENTIAL
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity

/**
 * Asks for the phone's own PIN, pattern or password, and for nothing less.
 *
 * This is what a forgotten vault PIN is reset with. A fingerprint or a face will
 * not do: Android cannot say whose it is, and one that was added later is just
 * what [BiometricGuard] keeps out of the vault.
 */
object ScreenLock {
    private const val TAG = "ScreenLock"

    const val RESULT_OK = "ok"
    const val RESULT_CANCELLED = "cancelled"

    /** The phone has no screen lock. */
    const val RESULT_NONE = "none"

    /** Before Android 11 a prompt cannot leave fingerprints and faces out. */
    const val RESULT_BIOMETRICS = "biometrics"
    const val RESULT_ERROR = "error"

    /** Reports one of the RESULT_ values, exactly once. */
    fun confirm(activity: FragmentActivity, title: String, onResult: (String) -> Unit) {
        if (!activity.getSystemService(KeyguardManager::class.java).isDeviceSecure) return onResult(RESULT_NONE)
        val accepted = when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.R -> DEVICE_CREDENTIAL
            // With none on the phone, only the screen lock is left to ask for.
            // Taking them off the phone needs the screen lock too.
            BiometricManager.from(activity).canAuthenticate(BIOMETRIC_WEAK) == BiometricManager.BIOMETRIC_SUCCESS ->
                return onResult(RESULT_BIOMETRICS)
            else -> BIOMETRIC_WEAK or DEVICE_CREDENTIAL
        }

        var answered = false
        fun answer(result: String) {
            if (answered) return
            answered = true
            onResult(result)
        }

        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) = answer(
                if (result.authenticationType == BiometricPrompt.AUTHENTICATION_RESULT_TYPE_BIOMETRIC) RESULT_ERROR
                else RESULT_OK
            )

            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) = answer(
                when (errorCode) {
                    BiometricPrompt.ERROR_USER_CANCELED,
                    BiometricPrompt.ERROR_CANCELED,
                    BiometricPrompt.ERROR_NEGATIVE_BUTTON,
                    BiometricPrompt.ERROR_TIMEOUT -> RESULT_CANCELLED
                    BiometricPrompt.ERROR_NO_DEVICE_CREDENTIAL -> RESULT_NONE
                    else -> RESULT_ERROR
                }
            )
        }

        try {
            val info = BiometricPrompt.PromptInfo.Builder().setTitle(title).setAllowedAuthenticators(accepted).build()
            BiometricPrompt(activity, ContextCompat.getMainExecutor(activity), callback).authenticate(info)
        } catch (e: Exception) {
            Log.w(TAG, "Could not ask for the screen lock: ${e.message}")
            answer(RESULT_ERROR)
        }
    }
}
