/*
 * Copyright 2026 geary-customized contributors
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Local patch (geary-customized): the font used by Geary.
 *
 * The chosen family and size (GSettings `custom-font-family` and
 * `custom-font-size`) apply to the interface and to emails that don't
 * set a font of their own, in place of the desktop fonts. An empty
 * family or a size of 0 keeps the desktop's.
 *
 * Fonts can be downloaded from Google Fonts, as TrueType files only
 * (WOFF fonts hang WebKitGTK), into `~/.local/share/fonts/geary`.
 */
public class Components.FontSettings : GLib.Object {

    public const string FAMILY_KEY = "custom-font-family";
    public const string SIZE_KEY = "custom-font-size";

    /** Fonts offered in the preferences, installed or to download. */
    public const string[] SUGGESTED = {
        "Cantarell",
        "Ubuntu",
        "Noto Sans",
        "DejaVu Sans",
        "Inter",
        "Roboto",
        "Open Sans",
        "Lato",
        "Source Sans 3",
        "Nunito",
        "IBM Plex Sans",
        "Fira Sans",
        "Atkinson Hyperlegible",
        "Lexend",
        "OpenDyslexic",
        "Merriweather",
        "Lora",
    };

    private const string GOOGLE_CSS = "https://fonts.googleapis.com/css2?family=%s";
    private const string GOOGLE_FILES = "https://fonts.gstatic.com/";
    private const int MAX_FONT_FILE = 8 * 1024 * 1024;

    private static FontSettings? instance = null;

    /** Returns the shared instance. */
    public static FontSettings get_default() {
        if (FontSettings.instance == null) {
            FontSettings.instance = new FontSettings();
        }
        return FontSettings.instance;
    }

    /** The chosen family, or "" for the desktop font. */
    public string family {
        owned get { return this.settings.get_string(FAMILY_KEY); }
        set { this.settings.set_string(FAMILY_KEY, value); }
    }

    /** The chosen size in points, or 0 for the desktop size. */
    public int size {
        get { return this.settings.get_int(SIZE_KEY); }
        set { this.settings.set_int(SIZE_KEY, value); }
    }

    /** Emitted when the family or size changes. */
    public signal void changed();

    private GLib.Settings settings;
    private GLib.Settings desktop;
    private bool applying = false;


    private FontSettings() {
        this.settings = new GLib.Settings(Application.Client.SCHEMA_ID);
        this.desktop = new GLib.Settings("org.gnome.desktop.interface");
        this.settings.changed[FAMILY_KEY].connect(on_changed);
        this.settings.changed[SIZE_KEY].connect(on_changed);
    }

    /**
     * Combines the chosen family and size with a desktop font
     * description, such as "Cantarell 11".
     */
    public string combine(string desktop_font) {
        var font = Pango.FontDescription.from_string(desktop_font);
        string chosen = this.family;
        if (chosen != "") {
            font.set_family(chosen);
        }
        if (this.size > 0) {
            font.set_size(this.size * Pango.SCALE);
        }
        return font.to_string();
    }

    /** Applies the font to the interface. Call once at startup. */
    public void apply_to_interface() {
        Gtk.Settings? gtk = Gtk.Settings.get_default();
        if (gtk == null) {
            return;
        }
        this.applying = true;
        gtk.gtk_font_name = combine(this.desktop.get_string("font-name"));
        this.applying = false;

        // The desktop resets it when its own font changes
        gtk.notify["gtk-font-name"].connect(() => {
            if (!this.applying) {
                GLib.Idle.add(() => {
                    apply_to_interface_now();
                    return GLib.Source.REMOVE;
                });
            }
        });
    }

    private void apply_to_interface_now() {
        Gtk.Settings? gtk = Gtk.Settings.get_default();
        if (gtk != null) {
            string wanted = combine(this.desktop.get_string("font-name"));
            if (gtk.gtk_font_name != wanted) {
                this.applying = true;
                gtk.gtk_font_name = wanted;
                this.applying = false;
            }
        }
    }

    /** Whether a family is installed on this computer. */
    public bool is_installed(string family) {
        Pango.FontMap map = Pango.CairoFontMap.get_default();
        Pango.FontFamily[] families;
        map.list_families(out families);
        foreach (var installed in families) {
            if (installed.get_name().down() == family.down()) {
                return true;
            }
        }
        return false;
    }

    /**
     * Downloads a family from Google Fonts, regular, bold and their
     * italics when they exist.
     *
     * Returns the number of files installed. Throws if the family
     * doesn't exist on Google Fonts or can't be downloaded.
     */
    public async int download(string family, GLib.Cancellable? cancellable)
        throws GLib.Error {
        string name = family.strip();
        if (name == "") {
            throw new GLib.IOError.INVALID_ARGUMENT(_("No font name"));
        }

        var session = new Soup.Session();
        session.timeout = 20;
        // A plain user agent gets TrueType files, not WOFF ones
        session.user_agent = "Geary";

        string query = GLib.Uri.escape_string(name, null, false).replace("%20", "+");
        string[] variants = {
            ":ital,wght@0,400;0,700;1,400;1,700",
            ":wght@400;700",
            "",
        };
        string? css = null;
        foreach (string variant in variants) {
            var message = new Soup.Message(
                "GET", GOOGLE_CSS.printf(query + variant)
            );
            GLib.Bytes bytes = yield session.send_and_read_async(
                message, GLib.Priority.DEFAULT, cancellable
            );
            if (message.status_code == Soup.Status.OK) {
                css = (string) bytes.get_data();
                break;
            }
        }
        if (css == null) {
            throw new GLib.IOError.NOT_FOUND(
                // Translators: Error when downloading a font, %s is its name
                _("“%s” was not found on Google Fonts").printf(name)
            );
        }

        GLib.File dir = GLib.File.new_for_path(
            GLib.Path.build_filename(
                GLib.Environment.get_user_data_dir(),
                "fonts", "geary", name.replace("/", "_")
            )
        );
        try {
            dir.make_directory_with_parents(cancellable);
        } catch (GLib.IOError.EXISTS err) {
            // Fine
        }

        int count = 0;
        var face = new GLib.Regex(
            "font-style:\\s*(\\w+);\\s*font-weight:\\s*(\\d+);[^}]*?url\\((https://[^)]+)\\)\\s*format\\('(truetype|opentype)'\\)",
            GLib.RegexCompileFlags.DOTALL
        );
        GLib.MatchInfo info;
        face.match(css, 0, out info);
        while (info.matches()) {
            string style = info.fetch(1);
            string weight = info.fetch(2);
            string url = info.fetch(3);
            string ext = info.fetch(4) == "opentype" ? "otf" : "ttf";
            if (url.has_prefix(GOOGLE_FILES)) {
                var message = new Soup.Message("GET", url);
                GLib.Bytes bytes = yield session.send_and_read_async(
                    message, GLib.Priority.DEFAULT, cancellable
                );
                if (message.status_code == Soup.Status.OK &&
                    bytes.get_size() > 0 &&
                    bytes.get_size() <= MAX_FONT_FILE) {
                    GLib.File file = dir.get_child(
                        "%s-%s-%s.%s".printf(
                            name.replace(" ", ""), style, weight, ext
                        )
                    );
                    yield file.replace_contents_async(
                        bytes.get_data(), null, false,
                        REPLACE_DESTINATION, cancellable, null
                    );
                    count++;
                }
            }
            info.next();
        }
        if (count == 0) {
            throw new GLib.IOError.FAILED(
                // Translators: Error when downloading a font, %s is its name
                _("No TrueType file for “%s” could be downloaded").printf(name)
            );
        }

        yield refresh_fonts(dir, cancellable);
        return count;
    }

    /** Makes newly installed fonts visible without restarting. */
    private async void refresh_fonts(GLib.File dir,
                                     GLib.Cancellable? cancellable) {
        try {
            var cache = new GLib.Subprocess(
                GLib.SubprocessFlags.STDOUT_SILENCE |
                GLib.SubprocessFlags.STDERR_SILENCE,
                "fc-cache", "-f", dir.get_path()
            );
            yield cache.wait_async(cancellable);
        } catch (GLib.Error err) {
            debug("fc-cache failed: %s", err.message);
        }
        // Tells GTK and Pango to reload the font configuration
        Gtk.Settings? gtk = Gtk.Settings.get_default();
        if (gtk != null) {
            gtk.gtk_fontconfig_timestamp = (uint) (
                GLib.get_real_time() / GLib.TimeSpan.SECOND
            );
        }
    }

    private void on_changed() {
        apply_to_interface_now();
        changed();
    }
}
