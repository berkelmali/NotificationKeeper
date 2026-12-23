package com.example.notification_keeper.service

/**
 * Text compared the way people mean it in Turkish and English: lower case,
 * every Turkish i (ı, İ, I) as i, ş ğ ü ö ç as s g u o c, and no circumflex
 * ("hâlâ" as "hala"), one character for one so positions stay put.
 *
 * Done by hand rather than with a case-insensitive regex: Android's regex
 * engine (ICU) and the JVM's fold the Turkish i's differently, so the same
 * pattern would match "İADE" on one and not the other - and SMS often drop
 * the Turkish letters altogether ("sifre" for "şifre").
 */
object TextFolding {
    fun fold(s: String): String = buildString(s.length) {
        for (c in s) {
            append(
                when (c) {
                    'ı', 'İ', 'I' -> 'i'
                    'ş', 'Ş' -> 's'
                    'ğ', 'Ğ' -> 'g'
                    'ü', 'Ü' -> 'u'
                    'ö', 'Ö' -> 'o'
                    'ç', 'Ç' -> 'c'
                    'â', 'Â' -> 'a'
                    'î', 'Î' -> 'i'
                    'û', 'Û' -> 'u'
                    else -> Character.toLowerCase(c)
                }
            )
        }
    }
}
