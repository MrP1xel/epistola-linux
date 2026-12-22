/*
 * Copyright 2026 geary-customized contributors
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Local patch (geary-customized): colours of folder and smart
 * mailbox icons.
 *
 * Colours are stored in the `folder-colors` GSettings key as a
 * dictionary from a key (see {@link folder_key} and {@link
 * smart_mailbox_key}) to a CSS colour such as `#3584e4`. Anything
 * without a colour of its own is drawn in {@link DEFAULT_COLOR}.
 */
public class Components.FolderColors : GLib.Object {

    /** GNOME blue. */
    public const string DEFAULT_COLOR = "#3584e4";

    private const string SETTINGS_KEY = "folder-colors";

    private static FolderColors? instance = null;

    /** Returns the shared instance. */
    public static FolderColors get_default() {
        if (FolderColors.instance == null) {
            FolderColors.instance = new FolderColors();
        }
        return FolderColors.instance;
    }

    /** Key identifying a folder of an account. */
    public static string folder_key(Geary.Folder folder) {
        return "folder:%s:%s".printf(
            folder.account.information.id,
            string.joinv("/", folder.path.as_array())
        );
    }

    /** Key identifying a smart mailbox, by its name. */
    public static string smart_mailbox_key(string name) {
        return "smart:" + name;
    }

    /** Emitted when any colour changes. */
    public signal void changed();

    private GLib.Settings settings;
    private Gee.Map<string,string> colors = new Gee.HashMap<string,string>();
    private Gee.Map<string,Gdk.Pixbuf> icons = new Gee.HashMap<string,Gdk.Pixbuf>();


    private FolderColors() {
        this.settings = new GLib.Settings(Application.Client.SCHEMA_ID);
        load();
        this.settings.changed[SETTINGS_KEY].connect(() => {
            load();
            this.icons.clear();
            changed();
        });
        Gtk.IconTheme.get_default().changed.connect(() => {
            this.icons.clear();
        });
    }

    /** Returns the colour of the given key, or the default one. */
    public string get_color(string key) {
        string? color = this.colors.get(key);
        return color ?? DEFAULT_COLOR;
    }

    /** Sets the colour of a key, or resets it when null. */
    public void set_color(string key, string? color) {
        if (color == null || color == DEFAULT_COLOR) {
            this.colors.unset(key);
        } else {
            this.colors.set(key, color);
        }
        var builder = new GLib.VariantBuilder(new GLib.VariantType("a{ss}"));
        foreach (var entry in this.colors.entries) {
            builder.add("{ss}", entry.key, entry.value);
        }
        this.settings.set_value(SETTINGS_KEY, builder.end());
    }

    /** Renames a key, keeping its colour. */
    public void rename(string old_key, string new_key) {
        string? color = this.colors.get(old_key);
        if (color != null) {
            this.colors.unset(old_key);
            set_color(new_key, color);
        }
    }

    /**
     * Returns the symbolic icon drawn in the colour of the key.
     */
    public Gdk.Pixbuf? get_icon(string icon_name, string key, int size) {
        string color = get_color(key);
        string cache_key = "%s|%s|%d".printf(icon_name, color, size);
        Gdk.Pixbuf? pixbuf = this.icons.get(cache_key);
        if (pixbuf == null) {
            var rgba = Gdk.RGBA();
            if (!rgba.parse(color)) {
                rgba.parse(DEFAULT_COLOR);
            }
            Gtk.IconInfo? info = Gtk.IconTheme.get_default().lookup_icon(
                icon_name, size, Gtk.IconLookupFlags.FORCE_SYMBOLIC
            );
            if (info != null) {
                try {
                    bool was_symbolic;
                    pixbuf = info.load_symbolic(
                        rgba, null, null, null, out was_symbolic
                    );
                    this.icons.set(cache_key, pixbuf);
                } catch (GLib.Error err) {
                    debug("Could not load icon %s: %s", icon_name, err.message);
                }
            }
        }
        return pixbuf;
    }

    /** Shows a dialog to choose the colour of a key. */
    public void choose(Gtk.Widget? parent, string key, string title) {
        Gtk.Window? window = null;
        if (parent != null) {
            window = parent.get_toplevel() as Gtk.Window;
        }
        if (window == null) {
            var app = GLib.Application.get_default() as Gtk.Application;
            if (app != null) {
                window = app.active_window;
            }
        }

        var dialog = new Gtk.ColorChooserDialog(title, window);
        dialog.use_alpha = false;
        var rgba = Gdk.RGBA();
        rgba.parse(get_color(key));
        dialog.rgba = rgba;
        // Translators: Button resetting a folder colour to the default
        dialog.add_button(_("_Default"), 1);
        dialog.response.connect((response) => {
            if (response == Gtk.ResponseType.OK) {
                var chosen = dialog.rgba;
                set_color(key, "#%02x%02x%02x".printf(
                    (uint) (chosen.red * 255 + 0.5),
                    (uint) (chosen.green * 255 + 0.5),
                    (uint) (chosen.blue * 255 + 0.5)
                ));
            } else if (response == 1) {
                set_color(key, null);
            }
            dialog.destroy();
        });
        dialog.show();
    }

    /** Builds a menu with a single "Colour…" item for a key. */
    public Gtk.Menu new_menu(Gtk.Widget? parent, string key, string title) {
        var menu = new Gtk.Menu();
        // Translators: Context menu item of a folder or smart mailbox
        var item = new Gtk.MenuItem.with_mnemonic(_("_Color…"));
        item.activate.connect(() => { choose(parent, key, title); });
        menu.append(item);
        menu.show_all();
        return menu;
    }

    private void load() {
        this.colors.clear();
        GLib.Variant value = this.settings.get_value(SETTINGS_KEY);
        var iter = value.iterator();
        string key, color;
        while (iter.next("{ss}", out key, out color)) {
            this.colors.set(key, color);
        }
    }
}
