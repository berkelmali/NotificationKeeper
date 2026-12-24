package com.example.notification_keeper.bridge

/** What of this phone goes to the other one. SMS and calls to begin with, and no app until it is picked. */
data class Choice(
    val sms: Boolean = true,
    /** Only an SMS with a one-time code in it. */
    val codesOnly: Boolean = false,
    val calls: Boolean = true,
    /** Whether [apps] are the ones that go, or the ones that do not. */
    val onlyListed: Boolean = true,
    val apps: Set<String> = emptySet(),
) {
    /**
     * Whether what [app] posts goes. One that is hidden behind the PIN here does
     * not come along with "all but these": it goes when it was picked itself.
     */
    fun allows(app: String, isHidden: Boolean): Boolean =
        if (onlyListed) app in apps else app !in apps && !isHidden
}
