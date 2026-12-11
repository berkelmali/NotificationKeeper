package com.example.notification_keeper.service

/**
 * What an instant alert may show, decided apart from building it so it can be
 * unit-tested without a phone.
 *
 * While the vault is on, an alert only says that something arrived: not the
 * code, not the notification's title, not who deleted a message - the vault
 * keeps the home screen widget and the app switcher just as quiet - and it
 * offers no "Copy code" button.
 */
object InstantAlertPlan {

    /** The alert's text, by kind; the listener turns it into a localized string. */
    sealed class Body {
        /** "482913 — tap to view". */
        data class Code(val code: String) : Body()

        /** The notification's title, or for a deleted message who deleted it. */
        data class Text(val text: String) : Body()

        /** Something arrived; open the app to see it. */
        object Locked : Body()

        /** Nothing to name. */
        object Fallback : Body()
    }

    /** [copyCode] is what the "Copy code" button copies; null means no button. */
    class Plan(val body: Body, val copyCode: String?)

    /** An alert for a captured code or a Keyword Radar match. */
    fun capture(isOtp: Boolean, title: String?, code: String?, vaultOn: Boolean): Plan = when {
        vaultOn -> Plan(Body.Locked, null)
        isOtp && !code.isNullOrBlank() -> Plan(Body.Code(code), code)
        !title.isNullOrBlank() -> Plan(Body.Text(title), null)
        else -> Plan(Body.Fallback, null)
    }

    /** An alert for a message its sender deleted: who did it, unless the vault is on. */
    fun recall(who: String?, vaultOn: Boolean): Body =
        if (vaultOn || who.isNullOrBlank()) Body.Fallback else Body.Text(who)
}
