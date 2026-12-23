/*
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later).  See the COPYING file in this distribution.
 */

/** A parcel, put together from every email about it. */
public class Parcels.Parcel : GLib.Object {


    /** With no news for this long, a parcel isn't on its way any more. */
    private const int STALE_DAYS = 30;


    /** One email about the parcel. */
    public class Entry : GLib.Object {

        public Notice notice { get; private set; }
        public Geary.EmailIdentifier? id { get; private set; }

        public Entry(Notice notice, Geary.EmailIdentifier? id) {
            this.notice = notice;
            this.id = id;
        }

    }


    /** The account that received the email. */
    public Geary.Account? account { get; private set; }

    /** Email about this parcel, oldest first. */
    public Gee.List<Entry> entries {
        get; private set; default = new Gee.ArrayList<Entry>();
    }

    public string carrier {
        owned get { return this.entries[0].notice.carrier; }
    }

    public string? reference {
        get; private set; default = null;
    }

    public string? product {
        get; private set; default = null;
    }

    /** The furthest step any email announced. */
    public Status status { get; private set; default = Status.UPDATED; }

    /** Day of the delivery, from the last email that gave one. */
    public GLib.DateTime? expected { get; private set; default = null; }

    public bool is_delayed { get; private set; default = false; }

    /** When the last email was received. */
    public GLib.DateTime updated {
        get { return this.entries.last().notice.received; }
    }


    /**
     * Groups email into parcels. Entries can be in any order.
     */
    public static Gee.List<Parcel> group(Geary.Account? account,
                                         Gee.Collection<Entry> entries) {
        var sorted = new Gee.ArrayList<Entry>();
        sorted.add_all(entries);
        sorted.sort((a, b) => a.notice.received.compare(b.notice.received));

        var parcels = new Gee.ArrayList<Parcel>();
        foreach (var entry in sorted) {
            Parcel? found = null;
            // The most recent first: the same product may have been
            // ordered twice
            for (int i = parcels.size - 1; i >= 0 && found == null; i--) {
                if (parcels[i].matches(entry.notice)) {
                    found = parcels[i];
                }
            }
            if (found == null) {
                found = new Parcel(account);
                parcels.add(found);
            }
            found.add(entry);
        }
        return parcels;
    }

    /**
     * Orders parcels on their way: next delivery first, then those
     * without a date, the most recent news first.
     */
    public static int compare_active(Parcel a, Parcel b) {
        if (a.expected != null && b.expected != null) {
            int order = a.expected.compare(b.expected);
            if (order != 0) {
                return order;
            }
        } else if (a.expected != null) {
            return -1;
        } else if (b.expected != null) {
            return 1;
        }
        return compare_updated(a, b);
    }

    /** Orders parcels with the most recent news first. */
    public static int compare_updated(Parcel a, Parcel b) {
        return b.updated.compare(a.updated);
    }

    private Parcel(Geary.Account? account) {
        this.account = account;
    }

    /** Whether the parcel is still on its way. */
    public bool is_active(GLib.DateTime now) {
        return (
            !this.status.is_final() &&
            now.difference(this.updated) < STALE_DAYS * GLib.TimeSpan.DAY
        );
    }

    /** Name to show: the product, or else the reference. */
    public string get_title() {
        if (this.product != null) {
            return this.product;
        }
        if (this.reference != null) {
            // Translators: Name of a parcel, with its tracking number
            return _("Parcel %s").printf(this.reference);
        }
        // Translators: Name of a parcel nothing is known about
        return _("Parcel");
    }

    /** Day of the delivery in as few words as possible, or null. */
    public string? get_day_label(GLib.DateTime now) {
        return (this.expected != null && !this.status.is_final())
            ? format_day(this.expected, now, false) : null;
    }

    /** One line saying where the parcel is, and when it will arrive. */
    public string get_summary(GLib.DateTime now) {
        string state;
        if (this.is_delayed && !this.status.is_final()) {
            // Translators: State of a parcel in the conversation list
            state = _("Parcel delayed");
        } else {
            switch (this.status) {
            case ORDERED:
                state = this.status.to_label();
                break;
            case SHIPPED:
                // Translators: State of a parcel in the conversation list
                state = _("Parcel shipped");
                break;
            case OUT_FOR_DELIVERY:
                state = this.status.to_label();
                break;
            case READY_FOR_PICKUP:
                // Translators: State of a parcel in the conversation list
                state = _("Parcel to pick up");
                break;
            case DELIVERED:
                // Translators: State of a parcel in the conversation list
                state = _("Parcel delivered");
                break;
            case CANCELLED:
                state = this.status.to_label();
                break;
            default:
                // Translators: State of a parcel in the conversation list
                state = _("Parcel on its way");
                break;
            }
        }

        if (this.expected == null || this.status.is_final()) {
            return state;
        }
        string day = format_day(this.expected, now, true);
        if (this.status == READY_FOR_PICKUP) {
            // Translators: Parcel state, then the last day to pick it
            // up, such as "Parcel to pick up · Before Friday"
            return _("%s · Before %s").printf(state, day);
        }
        // Translators: Parcel state, then its delivery day, such as
        // "Parcel shipped · Delivery tomorrow"
        return _("%s · Delivery %s").printf(state, day);
    }

    /**
     * "today", "tomorrow", a weekday, or a date further away.
     *
     * In some languages, a date is not written the same way in the
     * middle of a sentence and on its own.
     */
    internal static string format_day(GLib.DateTime day,
                                      GLib.DateTime now,
                                      bool in_sentence) {
        var today = new GLib.DateTime.local(
            now.get_year(), now.get_month(), now.get_day_of_month(), 0, 0, 0
        );
        var midnight = new GLib.DateTime.local(
            day.get_year(), day.get_month(), day.get_day_of_month(), 0, 0, 0
        );
        // Rounded, since some days last 23 or 25 hours
        int days = (int) Math.round(
            (double) midnight.difference(today) / GLib.TimeSpan.DAY
        );
        if (days == 0) {
            // Translators: Day of a delivery, in the middle of a sentence
            return _("today");
        }
        if (days == 1) {
            // Translators: Day of a delivery, in the middle of a sentence
            return _("tomorrow");
        }
        if (days > 1 && days < 7) {
            return day.format("%A");
        }
        return day.format(
            in_sentence
            // Translators: Day of a delivery after "Delivery" or
            // "Before", as a date format for g_date_time_format(),
            // such as "Dec 26"
            ? C_("Delivery day", "%b %-e")
            : _("%b %-e")
        );
    }

    private bool matches(Notice notice) {
        if (this.carrier != notice.carrier) {
            return false;
        }
        bool same_product = (
            this.product != null && notice.product != null &&
            is_same_product(this.product, notice.product)
        );
        if (this.reference != null && notice.reference != null) {
            // An order can be sent as several parcels
            return this.reference == notice.reference && (
                same_product ||
                this.product == null || notice.product == null ||
                // "Ordered: X and 2 more", then "Shipped: Y"
                is_order_of_several()
            );
        }
        // Without a number to compare, the same product may have
        // been ordered again since
        return same_product && !this.status.is_final();
    }

    private bool is_order_of_several() {
        return (
            this.status == ORDERED &&
            this.entries.last().notice.has_other_products
        );
    }

    /** Subjects cut long names, not always at the same place. */
    private static bool is_same_product(string a, string b) {
        string x = a.casefold();
        string y = b.casefold();
        return x == y || (
            int.min(x.char_count(), y.char_count()) >= 8 &&
            (x.has_prefix(y) || y.has_prefix(x))
        );
    }

    private void add(Entry entry) {
        Notice notice = entry.notice;
        // The first shipment gives its name to an order of several
        bool rename = !this.entries.is_empty && is_order_of_several();
        this.entries.add(entry);
        if (this.reference == null) {
            this.reference = notice.reference;
        }
        if (this.product == null || rename ||
            (notice.product != null &&
             notice.product.length > this.product.length)) {
            this.product = notice.product ?? this.product;
        }
        if (notice.expected != null) {
            this.expected = notice.expected;
        }
        if (notice.status == UPDATED) {
            this.is_delayed = notice.is_delayed;
        } else {
            // Email can arrive in the wrong order: never go back
            if (notice.status > this.status) {
                this.status = notice.status;
            }
            this.is_delayed = notice.is_delayed;
        }
    }

}
