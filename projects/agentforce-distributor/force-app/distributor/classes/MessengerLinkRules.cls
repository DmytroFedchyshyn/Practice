/**
 * Rules for tying a messenger chat to a partner account (D-74), with no database: what a one-time code looks like,
 * how long it lives, and how codes and chat ids are hashed so neither is stored in clear.
 */
public with sharing class MessengerLinkRules {
    public static final Integer CODE_LENGTH = 8;
    public static final Integer CODE_MINUTES = 30;
    /** No 0/O, 1/I/L: a partner types the code from a screen. */
    @TestVisible
    private static final String ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    private static final Pattern USER_HASH = Pattern.compile('^[0-9a-f]{64}$');

    /** A random code of CODE_LENGTH characters from the alphabet, from the platform's secure random source. */
    public static String newCode() {
        String code = '';
        for (Integer i = 0; i < CODE_LENGTH; i++) {
            // Math.mod keeps the sign, and Math.abs of the smallest Integer is still negative: shift into range.
            Integer index = Math.mod(Crypto.getRandomInteger(), ALPHABET.length());
            if (index < 0) {
                index += ALPHABET.length();
            }
            code += ALPHABET.substring(index, index + 1);
        }
        return code;
    }

    /** @return the code as issued (upper case, no spaces or dashes), or null when it cannot be one */
    public static String normalizeCode(String typed) {
        if (String.isBlank(typed)) {
            return null;
        }
        String code = typed.toUpperCase().replaceAll('[\\s-]', '');
        if (code.length() != CODE_LENGTH) {
            return null;
        }
        for (Integer i = 0; i < code.length(); i++) {
            if (!ALPHABET.contains(code.substring(i, i + 1))) {
                return null;
            }
        }
        return code;
    }

    public static String hash(String value) {
        return EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(value)));
    }

    /** The bridge sends the SHA-256 of the chat id in lower-case hex; anything else is refused. */
    public static Boolean isUserHash(String value) {
        return value != null && USER_HASH.matcher(value).matches();
    }

    public static Datetime expiresAt(Datetime issuedAt) {
        return issuedAt.addMinutes(CODE_MINUTES);
    }
}
