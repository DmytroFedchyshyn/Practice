/**
 * Rules for an order the agent places in the ERP (D-71), with no database: how the partner's order lines are
 * written, what a purchase order number may look like, and the idempotency key that makes a repeated order safe.
 */
public with sharing class ErpOrderRules {
    public static final Integer MAX_LINES = 20;
    public static final Integer MAX_QUANTITY = 10000;
    public static final Integer MAX_PURCHASE_ORDER_LENGTH = 40;
    /** The ERP takes a requested delivery day from tomorrow to this many days ahead (D-81). */
    public static final Integer MAX_DELIVERY_DAYS = 90;
    private static final Pattern ISO_DATE = Pattern.compile('\\d{4}-\\d{2}-\\d{2}');

    /** "2 x DST-1001": a whole number, x (or ×, *), a space, then a product code or a word of its name. */
    private static final Pattern LINE = Pattern.compile('^(\\d{1,6})\\s*[xX×*]\\s+(\\S.*)$');
    private static final Pattern PURCHASE_ORDER = Pattern.compile('^[A-Za-z0-9][A-Za-z0-9 ./_-]*$');

    public class ParsedLine {
        public Integer quantity;
        /** The product as the partner named it: a code or a word of the name. */
        public String product;

        public ParsedLine(Integer quantity, String product) {
            this.quantity = quantity;
            this.product = product;
        }
    }

    public class ParsedLines {
        public String errorCode;
        public String message;
        public List<ParsedLine> lines = new List<ParsedLine>();
    }

    /** Splits "2 x DST-1001; 10 x screws" into lines; one bad line refuses the whole text. */
    public static ParsedLines parseLines(String text) {
        ParsedLines parsed = new ParsedLines();
        if (String.isBlank(text)) {
            return refuse(parsed, 'LINES_REQUIRED', 'Tell me which products you want and how many of each.');
        }
        for (String part : text.split('[;\\n]')) {
            if (String.isBlank(part)) {
                continue;
            }
            Matcher m = LINE.matcher(part.trim());
            if (!m.matches()) {
                return refuse(
                    parsed,
                    'INVALID_LINES',
                    'I could not read "' +
                        part.trim() +
                        '"; write each line as a quantity and a product, for example 2 x DST-1001.'
                );
            }
            Integer quantity = Integer.valueOf(m.group(1));
            if (quantity < 1 || quantity > MAX_QUANTITY) {
                return refuse(
                    parsed,
                    'INVALID_QUANTITY',
                    'Each quantity must be a whole number from 1 to ' + MAX_QUANTITY + '.'
                );
            }
            parsed.lines.add(new ParsedLine(quantity, m.group(2).trim()));
        }
        if (parsed.lines.isEmpty()) {
            return refuse(parsed, 'LINES_REQUIRED', 'Tell me which products you want and how many of each.');
        }
        if (parsed.lines.size() > MAX_LINES) {
            return refuse(parsed, 'TOO_MANY_LINES', 'An order can hold at most ' + MAX_LINES + ' products.');
        }
        return parsed;
    }

    /** @return the purchase order number trimmed, or null when it is missing or not usable */
    public static String normalizePurchaseOrder(String value) {
        if (String.isBlank(value)) {
            return null;
        }
        String trimmed = value.trim();
        if (trimmed.length() > MAX_PURCHASE_ORDER_LENGTH || !PURCHASE_ORDER.matcher(trimmed).matches()) {
            return null;
        }
        return trimmed;
    }

    /**
     * The same partner and purchase order number always give the same key, so asking again for an order that was
     * already placed returns it instead of creating a second one. Case does not matter: PO-7 and po-7 are one order.
     */
    public static String idempotencyKey(String partnerCode, String purchaseOrder) {
        Blob digest = Crypto.generateDigest('SHA-256', Blob.valueOf(partnerCode + '|' + purchaseOrder.toUpperCase()));
        return 'po-' + EncodingUtil.convertToHex(digest).left(40);
    }

    /**
     * @return the requested delivery day of a YYYY-MM-DD text, or null when it is not a real day from tomorrow to
     *         MAX_DELIVERY_DAYS after today. A relative wish such as "next week" is not a day: the agent asks for one.
     */
    public static Date deliveryDate(String value, Date today) {
        if (String.isBlank(value) || !ISO_DATE.matcher(value.trim()).matches()) {
            return null;
        }
        Date day;
        try {
            day = Date.valueOf(value.trim());
        } catch (TypeException e) {
            return null;
        }
        if (day == null || String.valueOf(day) != value.trim()) {
            return null;
        }
        Integer ahead = today.daysBetween(day);
        return ahead >= 1 && ahead <= MAX_DELIVERY_DAYS ? day : null;
    }

    private static ParsedLines refuse(ParsedLines parsed, String errorCode, String message) {
        parsed.errorCode = errorCode;
        parsed.message = message;
        parsed.lines.clear();
        return parsed;
    }
}
