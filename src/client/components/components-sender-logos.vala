/*
 * Copyright 2026 geary-customized contributors
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Local patch (geary-customized): company logos for senders.
 *
 * For a sender's domain, looks in order for:
 *
 *  1. the BIMI logo the company publishes for its email (DNS TXT
 *     record `default._bimi.<domain>`), the one Apple Mail and Gmail
 *     show;
 *  2. the `apple-touch-icon.png` of its web site;
 *  3. its `favicon.ico`, if at least 32 pixels wide.
 *
 * Only the sender's own domain is contacted, never a third-party
 * service. Results, found or not, are cached per domain in
 * `~/.cache/geary/sender-logos`, so each domain is contacted at most
 * once a week. Personal email providers (Gmail, Outlook…) are
 * skipped: their logo would say nothing about the sender.
 */
public class Components.SenderLogos : GLib.Object {

    /** Size of the cached logo images, in pixels. */
    private const int SIZE = 96;
    /** Size of the logo inside the image, which is round-cropped. */
    private const int LOGO_SIZE = 62;
    private const int64 RETRY_AFTER_USEC = 7 * GLib.TimeSpan.DAY;
    private const int MAX_DOWNLOAD = 512 * 1024;

    private const string[] PERSONAL_DOMAINS = {
        "gmail.com", "googlemail.com", "outlook.com", "outlook.fr",
        "hotmail.com", "hotmail.fr", "live.com", "live.fr", "msn.com",
        "yahoo.com", "yahoo.fr", "ymail.com", "icloud.com", "me.com",
        "mac.com", "aol.com", "gmx.com", "gmx.fr", "gmx.de", "gmx.net",
        "web.de", "free.fr", "orange.fr", "wanadoo.fr", "sfr.fr",
        "neuf.fr", "laposte.net", "bbox.fr", "numericable.fr",
        "proton.me", "protonmail.com", "pm.me", "tutanota.com",
        "tuta.io", "yandex.com", "yandex.ru", "mail.ru", "zoho.com",
        "ik.me", "etik.com", "ikmail.com", "skynet.be", "telenet.be",
        "bluewin.ch", "posteo.de", "mailbox.org", "fastmail.com",
    };

    private static SenderLogos? instance = null;

    /** Returns the shared instance. */
    public static SenderLogos get_default() {
        if (SenderLogos.instance == null) {
            SenderLogos.instance = new SenderLogos();
        }
        return SenderLogos.instance;
    }

    /**
     * Returns the domain logos are looked up for: the registrable
     * domain, so `news.example.co.uk` gives `example.co.uk`.
     */
    public static string base_domain(string domain) {
        string lower = domain.strip().down();
        try {
            return Soup.tld_get_base_domain(lower);
        } catch (GLib.Error err) {
            return lower;
        }
    }

    /**
     * Whether an Authentication-Results header shows that the email
     * really comes from the given domain (DMARC, or else DKIM, passed
     * for it). Logos are only shown in that case, so that a forged
     * sender can't borrow a company's logo.
     */
    public static bool is_authenticated(string? header, string domain) {
        if (header == null) {
            return false;
        }
        string wanted = base_domain(domain);
        bool dkim_ok = false;
        foreach (string part in header.split(";")) {
            string result = part.strip().down();
            if (result.has_prefix("dmarc=pass")) {
                string? from = find_property(result, "header.from");
                if (from == null || base_domain(from) == wanted) {
                    return true;
                }
            } else if (result.has_prefix("dkim=pass")) {
                string? signer = find_property(result, "header.d");
                if (signer == null) {
                    signer = find_property(result, "header.i");
                    if (signer != null && "@" in signer) {
                        signer = signer.substring(signer.index_of("@") + 1);
                    }
                }
                if (signer != null && base_domain(signer) == wanted) {
                    dkim_ok = true;
                }
            }
        }
        return dkim_ok;
    }

    private static string? find_property(string result, string name) {
        foreach (string token in result.split_set(" \t\r\n")) {
            if (token.has_prefix(name + "=")) {
                return token.substring(name.length + 1).replace("\"", "");
            }
        }
        return null;
    }


    private Soup.Session session;
    private GLib.File cache_dir;
    private Gee.Map<string,Geary.Nonblocking.Event> pending =
        new Gee.HashMap<string,Geary.Nonblocking.Event>();


    private SenderLogos() {
        this.session = new Soup.Session();
        this.session.timeout = 6;
        this.session.user_agent = "Geary";
        this.cache_dir = GLib.File.new_for_path(
            GLib.Path.build_filename(
                GLib.Environment.get_user_cache_dir(), "geary", "sender-logos"
            )
        );
    }

    /**
     * Returns the logo for a sender's domain, or null if there is
     * none (the avatar's initials are then kept).
     */
    public async GLib.LoadableIcon? lookup(string domain,
                                           GLib.Cancellable? cancellable) {
        string dom = base_domain(domain);
        if (dom == "" || !("." in dom) || dom in PERSONAL_DOMAINS) {
            return null;
        }

        // Wait for a lookup of the same domain already running
        Geary.Nonblocking.Event? running = this.pending.get(dom);
        if (running != null) {
            try {
                yield running.wait_async(cancellable);
            } catch (GLib.Error err) {
                return null;
            }
            return cached(dom);
        }

        GLib.LoadableIcon? icon = cached(dom);
        if (icon != null || !should_retry(dom)) {
            return icon;
        }

        var event = new Geary.Nonblocking.Event();
        this.pending.set(dom, event);
        try {
            Gdk.Pixbuf? logo = yield fetch(dom);
            save(dom, logo);
        } finally {
            this.pending.unset(dom);
            event.blind_notify();
        }
        return cached(dom);
    }

    private GLib.File logo_file(string dom) {
        return this.cache_dir.get_child(dom + ".png");
    }

    private GLib.File none_file(string dom) {
        return this.cache_dir.get_child(dom + ".none");
    }

    private GLib.LoadableIcon? cached(string dom) {
        GLib.File file = logo_file(dom);
        return file.query_exists() ? new GLib.FileIcon(file) : null;
    }

    private bool should_retry(string dom) {
        try {
            GLib.FileInfo info = none_file(dom).query_info(
                GLib.FileAttribute.TIME_MODIFIED, NONE
            );
            var modified = info.get_modification_date_time();
            var now = new GLib.DateTime.now_utc();
            return modified == null ||
                now.difference(modified) > RETRY_AFTER_USEC;
        } catch (GLib.Error err) {
            // No ".none" marker: never tried
            return true;
        }
    }

    private void save(string dom, Gdk.Pixbuf? logo) {
        try {
            this.cache_dir.make_directory_with_parents();
        } catch (GLib.IOError.EXISTS err) {
            // Fine
        } catch (GLib.Error err) {
            debug("Could not create %s: %s", this.cache_dir.get_path(), err.message);
            return;
        }
        try {
            if (logo != null) {
                logo.savev(logo_file(dom).get_path(), "png", null, null);
                none_file(dom).delete();
            } else {
                none_file(dom).replace_contents(
                    {}, null, false, REPLACE_DESTINATION, null
                );
            }
        } catch (GLib.Error err) {
            // Deleting a missing ".none" file fails: nothing to do
        }
    }

    private async Gdk.Pixbuf? fetch(string dom) {
        string? bimi = yield lookup_bimi(dom);
        string[] urls = {};
        if (bimi != null) {
            urls += bimi;
        }
        urls += "https://%s/apple-touch-icon.png".printf(dom);
        urls += "https://www.%s/apple-touch-icon.png".printf(dom);
        urls += "https://%s/favicon.ico".printf(dom);

        foreach (string url in urls) {
            Gdk.Pixbuf? image = yield download(url);
            if (image != null &&
                image.width >= 32 && image.height >= 32) {
                return compose(image);
            }
        }
        return null;
    }

    private async string? lookup_bimi(string dom) {
        try {
            GLib.List<GLib.Variant> records =
                yield GLib.Resolver.get_default().lookup_records_async(
                    "default._bimi." + dom, GLib.ResolverRecordType.TXT, null
                );
            foreach (GLib.Variant record in records) {
                var text = new GLib.StringBuilder();
                GLib.VariantIter iter = record.get_child_value(0).iterator();
                string chunk;
                while (iter.next("s", out chunk)) {
                    text.append(chunk);
                }
                string value = text.str;
                if (!value.down().has_prefix("v=bimi1")) {
                    continue;
                }
                foreach (string tag in value.split(";")) {
                    string t = tag.strip();
                    if (t.down().has_prefix("l=")) {
                        string url = t.substring(2).strip();
                        if (url.has_prefix("https://")) {
                            return url;
                        }
                    }
                }
            }
        } catch (GLib.Error err) {
            // No BIMI record: common
        }
        return null;
    }

    private async Gdk.Pixbuf? download(string url) {
        try {
            var message = new Soup.Message("GET", url);
            if (message == null) {
                return null;
            }
            GLib.Bytes bytes = yield this.session.send_and_read_async(
                message, GLib.Priority.LOW, null
            );
            if (message.status_code != Soup.Status.OK ||
                bytes.get_size() == 0 ||
                bytes.get_size() > MAX_DOWNLOAD) {
                return null;
            }
            string? type = message.response_headers.get_content_type(null);
            if (type != null && !type.has_prefix("image/") &&
                type != "application/octet-stream") {
                // An HTML "not found" page, for example
                return null;
            }
            var stream = new GLib.MemoryInputStream.from_bytes(bytes);
            return yield new Gdk.Pixbuf.from_stream_at_scale_async(
                stream, SIZE * 2, SIZE * 2, true, null
            );
        } catch (GLib.Error err) {
            debug("No logo at %s: %s", url, err.message);
            return null;
        }
    }

    /** Centres the logo on a white square, which is drawn round. */
    private Gdk.Pixbuf compose(Gdk.Pixbuf image) {
        double scale = double.min(
            (double) LOGO_SIZE / image.width,
            (double) LOGO_SIZE / image.height
        );
        int width = int.max(1, (int) (image.width * scale));
        int height = int.max(1, (int) (image.height * scale));
        Gdk.Pixbuf scaled = image.scale_simple(
            width, height, Gdk.InterpType.BILINEAR
        );

        var result = new Gdk.Pixbuf(Gdk.Colorspace.RGB, true, 8, SIZE, SIZE);
        result.fill((uint32) 0xffffffffU);
        scaled.composite(
            result,
            (SIZE - width) / 2, (SIZE - height) / 2, width, height,
            (SIZE - width) / 2, (SIZE - height) / 2, 1, 1,
            Gdk.InterpType.BILINEAR, 255
        );
        return result;
    }
}
