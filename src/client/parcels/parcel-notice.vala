/*
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later).  See the COPYING file in this distribution.
 */

/** How far a parcel has got. */
public enum Parcels.Status {
    /** Not a step of its own, such as a new delivery date. */
    UPDATED,
    ORDERED,
    SHIPPED,
    OUT_FOR_DELIVERY,
    /** Waiting in a locker or a shop. */
    READY_FOR_PICKUP,
    DELIVERED,
    CANCELLED;

    /** Number of steps reached, out of {@link Parcels.STEPS}. */
    public int get_step() {
        switch (this) {
        case ORDERED:
            return 1;
        case SHIPPED:
            return 2;
        case OUT_FOR_DELIVERY:
        case READY_FOR_PICKUP:
            return 3;
        case DELIVERED:
            return 4;
        default:
            return 0;
        }
    }

    /** Whether nothing more is expected to happen to the parcel. */
    public bool is_final() {
        return this == DELIVERED || this == CANCELLED;
    }

    /** Short name of the step. */
    public string to_label() {
        switch (this) {
        case ORDERED:
            // Translators: Step of a parcel's delivery
            return _("Ordered");
        case SHIPPED:
            // Translators: Step of a parcel's delivery
            return _("Shipped");
        case OUT_FOR_DELIVERY:
            // Translators: Step of a parcel's delivery
            return _("Out for delivery");
        case READY_FOR_PICKUP:
            // Translators: Step of a parcel's delivery
            return _("To pick up");
        case DELIVERED:
            // Translators: Step of a parcel's delivery
            return _("Delivered");
        case CANCELLED:
            // Translators: Step of a parcel's delivery
            return _("Cancelled");
        default:
            // Translators: An email that only updates a delivery
            return _("Update");
        }
    }
}

namespace Parcels {

    /** Number of steps from the order to the delivery. */
    public const int STEPS = 4;

}

/**
 * What one email says about a parcel.
 *
 * Parsing has two parts. {@link recognise} only needs the sender and
 * the subject, and tells whether an email is about a parcel at all.
 * {@link read_body} then looks for the details only the body has: the
 * order number and the delivery date.
 */
public class Parcels.Notice : GLib.Object {


    private class Sender {

        public string name;
        /** Domains the email may come from, subdomains included. */
        public string[] domains;
        /** Shops announce the order itself, carriers do not. */
        public bool is_amazon;

        public Sender(string name, string[] domains, bool is_amazon = false) {
            this.name = name;
            this.domains = domains;
            this.is_amazon = is_amazon;
        }

    }

    private class Rule {

        public Status status;
        public GLib.Regex regex;

        public Rule(Status status, string pattern) throws GLib.RegexError {
            this.status = status;
            this.regex = new GLib.Regex(pattern, CASELESS | OPTIMIZE);
        }

    }

    // Add a carrier here for its email to be recognised. Its name
    // is also what is searched for in the From field, along with
    // its domains.
    private static Sender[]? senders = null;

    // Subjects of Amazon's email all start with the status
    private static Rule[] amazon_rules;
    // Other senders write it anywhere, so the first match wins
    private static Rule[] carrier_rules;

    private static GLib.Regex amazon_order;
    private static GLib.Regex tracking_number;
    private static GLib.Regex quoted;
    private static GLib.Regex trailing_dots;
    private static GLib.Regex date_label;
    private static GLib.Regex delayed;
    private static GLib.Regex full_date;
    private static GLib.Regex numeric_date;
    private static GLib.Regex spaces;
    private static GLib.Regex links;
    private static GLib.Regex other_products;


    /** Name of the shop or carrier. */
    public string carrier { get; private set; }

    public Status status { get; private set; }

    /** Order or tracking number, if the email has one. */
    public string? reference { get; private set; default = null; }

    /** Name of the product, if the email has one. */
    public string? product { get; private set; default = null; }

    /** Whether the email is about more products than the named one. */
    public bool has_other_products { get; private set; default = false; }

    /** Day of the delivery, if the email announces one. */
    public GLib.DateTime? expected { get; private set; default = null; }

    /** Whether the email says the delivery is late. */
    public bool is_delayed { get; private set; default = false; }

    /** When the email was received, in local time. */
    public GLib.DateTime received { get; private set; }

    private bool is_amazon;


    /** Names and domains to look for in the From field. */
    internal static Gee.List<string> get_search_terms() {
        init();
        var terms = new Gee.ArrayList<string>();
        foreach (unowned Sender sender in senders) {
            terms.add(sender.name);
            foreach (unowned string domain in sender.domains) {
                terms.add(domain);
            }
        }
        return terms;
    }

    /**
     * Returns the notice for an email, or null if it isn't about a
     * parcel, for example an advert from the same shop.
     */
    public static Notice? recognise(string from_address,
                                    string subject,
                                    GLib.DateTime received) {
        init();
        Sender? sender = find_sender(from_address);
        if (sender == null) {
            return null;
        }
        string text = clean(subject);
        foreach (unowned Rule rule in
                 sender.is_amazon ? amazon_rules : carrier_rules) {
            if (rule.regex.match(text)) {
                return new Notice(sender, rule.status, text, received);
            }
        }
        return null;
    }

    private static void init() {
        if (senders != null) {
            return;
        }
        try {
            amazon_rules = {
                new Rule(ORDERED, "^(commandé|ordered)\\b"),
                new Rule(SHIPPED, "^(expédié|shipped)\\b"),
                new Rule(SHIPPED, "^votre (colis|commande)\\b.*\\bexpédiée?\\b"),
                new Rule(ORDERED, "^votre commande amazon"),
                new Rule(OUT_FOR_DELIVERY, "^(en cours de livraison|out for delivery)\\b"),
                new Rule(OUT_FOR_DELIVERY, "^(arrivée?|arriving) (aujourd|today)"),
                new Rule(READY_FOR_PICKUP, "^colis prêt pour le retrait"),
                new Rule(DELIVERED, "^(livré|delivered|collecté)\\b"),
                new Rule(UPDATED, "^tentative de livraison"),
                new Rule(UPDATED, "^mise à jour (concernant la|de la date de) livraison"),
                new Rule(UPDATED, "^delivery update"),
                new Rule(CANCELLED, "^(articles? annulés?|commande annulée)\\b")
            };
            // "Your parcel will be delivered tomorrow" isn't a
            // delivery: only match what has been done
            carrier_rules = {
                new Rule(
                    READY_FOR_PICKUP,
                    "(prêt|disponible|à retirer|vous attend|arrivé)\\b.*\\b(retrait|relais|point|locker|consigne|bureau)" +
                    "|\\bà retirer\\b|\\bvous attend\\b|ready for (pick ?up|collection)"
                ),
                new Rule(
                    DELIVERED,
                    "\\b(a (bien )?été|est|bien) (livré|distribué|remis|récupéré)" +
                    "|^(colis )?(livré|distribué)\\b|\\bcolis (livré|distribué)\\b" +
                    "|(has been|was) delivered|^delivered\\b"
                ),
                new Rule(
                    OUT_FOR_DELIVERY,
                    "en cours de livraison|en livraison|livr(é|aison)\\b.*aujourd" +
                    "|arrive aujourd|out for delivery|(delivered|arriving) today"
                ),
                new Rule(
                    SHIPPED,
                    "\\b(expédiée?|pris en charge|en route|en chemin|en transit|en préparation)\\b" +
                    "|(sera|être) livré|\\barrive (demain|bientôt|le|lundi|mardi|mercredi|jeudi|vendredi|samedi)\\b" +
                    "|livraison (est )?(prévue|programmée|demain)|suivi de votre colis" +
                    "|\\b(shipped|on (its|the) way)\\b|will be delivered"
                )
            };

            amazon_order = new GLib.Regex("\\b\\d{3}-\\d{7}-\\d{7}\\b");
            // Letters around at least eight digits: "6A12345678901",
            // "XY123456789FR", "1Z999AA10123456784", "00340434161094".
            // The words before it keep phone numbers out.
            tracking_number = new GLib.Regex(
                "(?:colis|suivi|expédition|envoi|parcel|tracking|shipment)" +
                "(?: number| no| n[°ºo]| numéro)?[^\\w\\n]{0,4}(?:n[°ºo]\\s*)?:?\\s*" +
                "\\b((?=[A-Z0-9]*\\d{6})[A-Z0-9]{8,30})\\b",
                CASELESS
            );
            quoted = new GLib.Regex("[«\"“]\\s*(.+?)\\s*[»\"”]");
            trailing_dots = new GLib.Regex("(\\s*(\\.{2,}|…))+\\s*$");
            // The date often sits on the line after its label
            date_label = new GLib.Regex(
                "(?:livraison (?:est )?(?:prévue|estimée|programmée)|arrivée?\\b|arrive\\b" +
                "|livré maintenant|nouvelle date|date de livraison|sera livrée?" +
                "|retrait avant|à retirer avant" +
                "|arriving|now arriving|estimated delivery|delivery date|will be delivered)" +
                "(.{0,90})",
                CASELESS | DOTALL
            );
            delayed = new GLib.Regex(
                "\\b(en retard|retardée?|a pris du retard|running late|delayed)\\b",
                CASELESS
            );
            full_date = new GLib.Regex(
                "\\b(\\d{1,2})(?:er)?\\s+(jan|f[ée]v|feb|mar|avr|apr|mai|may|juin|jun|juil|jul|ao[uû]|aug|sep|oct|nov|d[ée]c)\\p{L}*\\.?(?:\\s+(\\d{4}))?",
                CASELESS
            );
            numeric_date = new GLib.Regex("\\b(\\d{1,2})/(\\d{1,2})(?:/(\\d{4}))?\\b");
            spaces = new GLib.Regex("[\\s\\x{00A0}\\x{202F}\\x{200B}\\x{200E}\\x{200F}]+");
            links = new GLib.Regex("https?://\\S+", CASELESS);
            other_products = new GLib.Regex(
                "\\b(et|and) \\d+ (autres?|other|more)\\b", CASELESS
            );
        } catch (GLib.RegexError err) {
            // The patterns are constant, so this is a coding error
            GLib.error("Invalid parcel pattern: %s", err.message);
        }

        senders = {
            new Sender(
                "Amazon",
                { "amazon.fr", "amazon.com", "amazon.de", "amazon.es",
                  "amazon.it", "amazon.co.uk", "amazon.com.be", "amazon.nl" },
                true
            ),
            new Sender("Colissimo", {
                "colissimo.fr", "notif-colissimo-laposte.info"
            }),
            new Sender("La Poste", { "laposte.fr", "laposte.info" }),
            new Sender("Chronopost", {
                "chronopost.fr", "chronopost.com", "notif-build-laposte.info"
            }),
            new Sender("Mondial Relay", { "mondialrelay.fr", "mondialrelay.com" }),
            new Sender("Relais Colis", { "relaiscolis.com" }),
            new Sender("Colis Privé", { "colisprive.com", "colisprive.fr" }),
            new Sender("DPD", {
                "dpd.fr", "dpd.com", "dpdgroup.com", "network.pickup.fr"
            }),
            new Sender("GLS", { "gls-france.com", "gls-group.com", "gls-group.eu" }),
            new Sender("UPS", { "ups.com" }),
            new Sender("DHL", { "dhl.com", "dhl.fr", "dhl.de" }),
            new Sender("FedEx", { "fedex.com" }),
            new Sender("TNT", { "tnt.com", "tnt.fr" })
        };
    }

    private static Sender? find_sender(string address) {
        string domain = address.substring(address.last_index_of_char('@') + 1).down();
        foreach (unowned Sender sender in senders) {
            foreach (unowned string known in sender.domains) {
                if (domain == known || domain.has_suffix("." + known)) {
                    return sender;
                }
            }
        }
        return null;
    }

    /** Single spaces only, no invisible characters and no links. */
    private static string clean(string text) {
        try {
            string plain = links.replace_literal(text.make_valid(), -1, 0, "");
            return spaces.replace_literal(plain, -1, 0, " ").strip();
        } catch (GLib.RegexError err) {
            return text;
        }
    }

    private Notice(Sender sender,
                   Status status,
                   string subject,
                   GLib.DateTime received) {
        this.carrier = sender.name;
        this.is_amazon = sender.is_amazon;
        this.status = status;
        this.received = received.to_local();

        GLib.MatchInfo match;
        if (quoted.match(subject, 0, out match)) {
            try {
                string name = trailing_dots.replace_literal(
                    match.fetch(1), -1, 0, ""
                );
                if (name != "") {
                    this.product = name;
                }
            } catch (GLib.RegexError err) {
                // No product name then
            }
        }
        this.has_other_products = other_products.match(subject);
        this.is_delayed = delayed.match(subject);
        this.reference = find_reference(subject);
        this.expected = find_expected(subject);
    }

    /** Completes this notice with the text of the email's body. */
    public void read_body(string body) {
        string text = clean(body);
        if (this.reference == null) {
            this.reference = find_reference(text);
        }
        if (this.status.is_final()) {
            return;
        }
        GLib.DateTime? date = find_expected(text);
        if (date != null) {
            this.expected = date;
        }
        // Only trust the body when the subject announces a change:
        // any email may explain what to do "in case of delay"
        if (this.status == UPDATED && delayed.match(text)) {
            this.is_delayed = true;
        }
    }

    private string? find_reference(string text) {
        GLib.MatchInfo match;
        if (this.is_amazon) {
            return amazon_order.match(text, 0, out match)
                ? match.fetch(0) : null;
        }
        return tracking_number.match(text, 0, out match)
            ? match.fetch(1).up() : null;
    }

    private GLib.DateTime? find_expected(string text) {
        GLib.MatchInfo match;
        date_label.match(text, 0, out match);
        try {
            while (match.matches()) {
                GLib.DateTime? date = parse_date(match.fetch(1), this.received);
                if (date != null) {
                    return date;
                }
                match.next();
            }
        } catch (GLib.RegexError err) {
            debug("Error looking for a delivery date: %s", err.message);
        }
        return null;
    }

    /**
     * Reads a day such as "demain", "vendredi" or "26 décembre".
     *
     * Days are relative to when the email was received, not to now.
     */
    internal static GLib.DateTime? parse_date(string text,
                                              GLib.DateTime received) {
        init();
        var today = new GLib.DateTime.local(
            received.get_year(), received.get_month(),
            received.get_day_of_month(), 0, 0, 0
        );

        string lower = text.down();
        GLib.MatchInfo match;
        int day = 0, month = 0, year = 0;
        int date_position = int.MAX;
        if (full_date.match(lower, 0, out match)) {
            day = int.parse(match.fetch(1));
            month = parse_month(match.fetch(2));
            year = parse_year(match);
        } else if (numeric_date.match(lower, 0, out match)) {
            day = int.parse(match.fetch(1));
            month = int.parse(match.fetch(2));
            year = parse_year(match);
        }
        if (month >= 1 && month <= 12 && day >= 1) {
            int end;
            match.fetch_pos(0, out date_position, out end);
        }

        // Several can be there, as in "demain, jeudi 24 décembre" or
        // "aujourd'hui. Commandé le 20 décembre": the first is the one
        int best = int.MAX;
        int offset = -1;
        find_day(lower, { "aujourd", "today", "ce jour" }, 0, ref best, ref offset);
        find_day(lower, { "après-demain" }, 2, ref best, ref offset);
        find_day(lower, { "demain", "tomorrow" }, 1, ref best, ref offset);
        string[,] weekdays = {
            { "lundi", "monday" }, { "mardi", "tuesday" },
            { "mercredi", "wednesday" }, { "jeudi", "thursday" },
            { "vendredi", "friday" }, { "samedi", "saturday" },
            { "dimanche", "sunday" }
        };
        int weekday_position = int.MAX;
        int weekday_offset = -1;
        for (int i = 0; i < 7; i++) {
            find_day(
                lower,
                { weekdays[i, 0], weekdays[i, 1] },
                (i + 1 - today.get_day_of_week() + 7) % 7,
                ref weekday_position, ref weekday_offset
            );
        }

        if (offset >= 0 && best < date_position && best < weekday_position) {
            return today.add_days(offset);
        }
        // "vendredi 26 décembre": the date says more than the weekday
        if (date_position != int.MAX) {
            if (year == 0) {
                year = today.get_year();
                // In December, "2 janvier" is next year's
                if (month < today.get_month() - 6) {
                    year++;
                } else if (month > today.get_month() + 6) {
                    year--;
                }
            }
            if (GLib.Date.valid_dmy(
                    (GLib.DateDay) day, (GLib.DateMonth) month,
                    (GLib.DateYear) year)) {
                return new GLib.DateTime.local(year, month, day, 0, 0, 0);
            }
        }
        if (weekday_offset >= 0) {
            return today.add_days(weekday_offset);
        }
        return null;
    }

    private static void find_day(string text, string[] words, int days,
                                 ref int best, ref int offset) {
        foreach (unowned string word in words) {
            int position = text.index_of(word);
            if (position >= 0 && position < best) {
                best = position;
                offset = days;
            }
        }
    }

    private static int parse_year(GLib.MatchInfo match) {
        string? year = match.fetch(3);
        return (year != null) ? int.parse(year) : 0;
    }

    /** Month from the start of its French or English name. */
    private static int parse_month(string name) {
        switch (name) {
        case "jan":
            return 1;
        case "fév":
        case "fev":
        case "feb":
            return 2;
        case "mar":
            return 3;
        case "avr":
        case "apr":
            return 4;
        case "mai":
        case "may":
            return 5;
        case "juin":
        case "jun":
            return 6;
        case "juil":
        case "jul":
            return 7;
        case "aoû":
        case "aou":
        case "aug":
            return 8;
        case "sep":
            return 9;
        case "oct":
            return 10;
        case "nov":
            return 11;
        case "déc":
        case "dec":
            return 12;
        default:
            return 0;
        }
    }

}
