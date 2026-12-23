/*
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

public class Parcels.Test : TestCase {


    private const string AMAZON = "shipment-tracking@amazon.fr";
    private const string ORDER = "404-1234567-7654321";
    private const string OTHER_ORDER = "404-9999999-7654321";


    // Wednesday
    private GLib.DateTime now = new GLib.DateTime.local(2026, 12, 23, 10, 0, 0);


    public Test() {
        base("Parcels.Test");
        add_test("amazon_subjects", amazon_subjects);
        add_test("carrier_subjects", carrier_subjects);
        add_test("ignored_email", ignored_email);
        add_test("dates", dates);
        add_test("amazon_body", amazon_body);
        add_test("carrier_references", carrier_references);
        add_test("group_by_order", group_by_order);
        add_test("group_order_of_several", group_order_of_several);
        add_test("group_same_product_twice", group_same_product_twice);
        add_test("delays", delays);
        add_test("active", active);
        add_test("days", days);
    }

    public void amazon_subjects() throws GLib.Error {
        assert_status(AMAZON, "Commandé : « Hunger Games, Tome 3 »", ORDERED);
        assert_status(AMAZON, "Expédié : « Hunger Games, Tome 3 »", SHIPPED);
        assert_status(AMAZON, "Expédié\u00a0: \"Hunger Games\"", SHIPPED);
        assert_status(AMAZON, "En cours de livraison : « X »", OUT_FOR_DELIVERY);
        assert_status(AMAZON, "Arrivée aujourd'hui : « X »", OUT_FOR_DELIVERY);
        assert_status(AMAZON, "Colis prêt pour le retrait", READY_FOR_PICKUP);
        assert_status(AMAZON, "Livré : « X »", DELIVERED);
        assert_status(AMAZON, "Mise à jour de la date de livraison", UPDATED);
        assert_status(AMAZON, "Article annulé : « X »", CANCELLED);
        assert_status(
            AMAZON, "Votre commande Amazon.fr de « X » a été expédiée !", SHIPPED
        );
        assert_equal(
            recognise(AMAZON, "Expédié : « Hunger Games, Tome 3... »").product,
            "Hunger Games, Tome 3"
        );
    }

    public void carrier_subjects() throws GLib.Error {
        string sender = "noreply@notif-colissimo-laposte.info";
        assert_status(sender, "Votre colis est en route", SHIPPED);
        assert_status(sender, "Votre colis sera livré demain", SHIPPED);
        assert_status(sender, "Votre colis sera livré aujourd'hui", OUT_FOR_DELIVERY);
        assert_status(sender, "Votre colis est en cours de livraison", OUT_FOR_DELIVERY);
        assert_status(sender, "Votre colis a été livré", DELIVERED);
        assert_status(sender, "Votre colis a bien été distribué", DELIVERED);
        assert_status(
            "info@mondialrelay.fr",
            "Votre colis est disponible dans votre Point Relais", READY_FOR_PICKUP
        );
        assert_status("x@dhl.com", "Your parcel has been delivered", DELIVERED);
    }

    public void ignored_email() throws GLib.Error {
        assert_null(recognise("store-news@amazon.fr", "Nos offres de Noël"));
        assert_null(recognise(AMAZON, "Votre retour de « X »"));
        assert_null(recognise("info@laposte.fr", "Vos timbres à prix réduit"));
        // Not from the shop or carrier it claims to be
        assert_null(recognise("a@amazon.fr.example.com", "Expédié : « X »"));
        assert_null(recognise("a@fakeamazon.fr", "Expédié : « X »"));
        assert_null(recognise("friend@example.com", "Expédié : « X »"));
    }

    public void dates() throws GLib.Error {
        assert_date("aujourd'hui", 2026, 12, 23);
        assert_date("demain", 2026, 12, 24);
        assert_date("après-demain", 2026, 12, 25);
        assert_date("vendredi", 2026, 12, 25);
        assert_date("mardi", 2026, 12, 29);
        assert_date("vendredi 8 janvier", 2027, 1, 8);
        assert_date("26 décembre 2026", 2026, 12, 26);
        assert_date("le 1er août 2027", 2027, 8, 1);
        assert_date("26 déc. - 28 déc.", 2026, 12, 26);
        assert_date("le 26/12/2026 avant 18h", 2026, 12, 26);
        assert_date("demain, 8h - 12h. Commandé le 20 décembre", 2026, 12, 24);
        assert_date("Thursday, December 24 tomorrow", 2026, 12, 24);
        assert_null(Notice.parse_date("bientôt", this.now));
        assert_null(Notice.parse_date("31 février 2027", this.now));
    }

    public void amazon_body() throws GLib.Error {
        var notice = recognise(AMAZON, "Expédié : « Hunger Games »");
        notice.read_body(
            "Bonjour,\nhttps://www.amazon.fr/404-0000000-0000000\n" +
            "Livraison prévue :\r\n  jeudi 24 décembre\n\nN° de commande\n" + ORDER
        );
        assert_equal(notice.reference, ORDER);
        assert_day(notice.expected, 2026, 12, 24);
    }

    public void carrier_references() throws GLib.Error {
        var notice = recognise(
            "x@laposte.fr", "Votre colis 6A12345678901 est en route"
        );
        assert_equal(notice.reference, "6A12345678901");
        notice = recognise("x@chronopost.fr", "Votre colis est en route");
        notice.read_body(
            "Service client 0969391391. Numéro de suivi : XY123456789FR"
        );
        assert_equal(notice.reference, "XY123456789FR");
    }

    public void group_by_order() throws GLib.Error {
        var parcels = group({
            entry(0, "Livré : « Autre chose »", OTHER_ORDER),
            entry(1, "Expédié : « Hunger Games, Tome 3 : La… »", ORDER + " Arrivée demain"),
            entry(3, "Commandé : « Hunger Games, Tome 3 : La révolte »", ORDER)
        });
        assert_equal<int?>(parcels.size, 2);
        assert_equal<int?>(parcels[0].entries.size, 2);
        assert_true(parcels[0].status == SHIPPED);
        assert_equal(
            parcels[0].product, "Hunger Games, Tome 3 : La révolte"
        );
        assert_day(parcels[0].expected, 2026, 12, 23);
        assert_true(parcels[1].status == DELIVERED);
    }

    public void group_order_of_several() throws GLib.Error {
        var parcels = group({
            entry(5, "Commandé : « Livre » et 2 autres articles", ORDER),
            entry(3, "Expédié : « Lampe de bureau »", ORDER),
            entry(2, "Expédié : « Chargeur »", ORDER)
        });
        assert_equal<int?>(parcels.size, 2);
        assert_equal(parcels[0].product, "Lampe de bureau");
        assert_equal<int?>(parcels[0].entries.size, 2);
        assert_equal(parcels[1].product, "Chargeur");
    }

    public void group_same_product_twice() throws GLib.Error {
        var parcels = group({
            entry(9, "Livré : « Café en grains »", ""),
            entry(1, "Expédié : « Café en grains »", "")
        });
        assert_equal<int?>(parcels.size, 2);
    }

    public void delays() throws GLib.Error {
        var parcels = group({
            entry(3, "Expédié : « X »", ORDER + " Arrivée demain"),
            entry(1, "Mise à jour concernant la livraison",
                  ORDER + " Votre colis est en retard. Nouvelle date : samedi")
        });
        assert_equal<int?>(parcels.size, 1);
        assert_true(parcels[0].is_delayed);
        assert_true(parcels[0].status == SHIPPED);
        assert_day(parcels[0].expected, 2026, 12, 26);
    }

    public void active() throws GLib.Error {
        var parcels = group({
            entry(40, "Expédié : « Perdu »", OTHER_ORDER),
            entry(2, "Expédié : « X »", ORDER)
        });
        assert_false(parcels[0].is_active(this.now));
        assert_true(parcels[1].is_active(this.now));
        parcels = group({ entry(1, "Livré : « X »", ORDER) });
        assert_false(parcels[0].is_active(this.now));
    }

    public void days() throws GLib.Error {
        var today = new GLib.DateTime.local(2026, 12, 23, 0, 0, 0);
        assert_equal(Parcel.format_day(today, this.now, false), _("today"));
        assert_equal(Parcel.format_day(today.add_days(1), this.now, false), _("tomorrow"));
        // Late in the evening is still today
        assert_equal(
            Parcel.format_day(today.add_hours(23), this.now, false), _("today")
        );
        assert_equal(
            Parcel.format_day(today.add_days(3), this.now, false),
            today.add_days(3).format("%A")
        );
        // "tomorrow", three days later, is a date in the past
        assert_equal(
            Parcel.format_day(today.add_days(-2), this.now, false),
            today.add_days(-2).format(_("%b %-e"))
        );
    }

    private Notice? recognise(string sender, string subject, int days_ago = 0) {
        return Notice.recognise(sender, subject, this.now.add_days(-days_ago));
    }

    private Parcel.Entry entry(int days_ago, string subject, string body) {
        Notice notice = recognise(AMAZON, subject, days_ago);
        notice.read_body(body);
        return new Parcel.Entry(notice, null);
    }

    private Gee.List<Parcel> group(Parcel.Entry[] entries) {
        return Parcel.group(null, new Gee.ArrayList<Parcel.Entry>.wrap(entries));
    }

    private void assert_status(string sender, string subject, Status expected)
        throws GLib.Error {
        Notice? notice = recognise(sender, subject);
        assert_non_null(notice, subject);
        assert_equal(notice.status.to_string(), expected.to_string(), subject);
    }

    private void assert_date(string text, int year, int month, int day)
        throws GLib.Error {
        assert_day(Notice.parse_date(text, this.now), year, month, day);
    }

    private void assert_day(GLib.DateTime? date, int year, int month, int day)
        throws GLib.Error {
        assert_non_null(date);
        assert_equal(
            date.format("%Y-%m-%d"), "%04d-%02d-%02d".printf(year, month, day)
        );
    }

}
