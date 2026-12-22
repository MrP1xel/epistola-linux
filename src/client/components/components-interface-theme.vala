/*
 * Copyright 2026 geary-customized contributors
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Local patch (geary-customized): colour themes of the interface.
 *
 * The chosen theme (GSettings `interface-theme`) recolours Geary only.
 * An empty value keeps the desktop's theme. The others are drawn on
 * top of Adwaita, which every GTK 3 installation has, so that they
 * look the same whatever the desktop's own theme is.
 */
public class Components.InterfaceTheme : GLib.Object {

    public const string THEME_KEY = "interface-theme";

    /** The GTK theme the colours are applied to. */
    private const string BASE_THEME = "Adwaita";

    private const string TEMPLATE = "/org/gnome/Geary/interface-theme.css";

    /** The colours of a theme. */
    public struct Palette {
        public unowned string id;
        public unowned string name;
        public bool dark;
        /** Window, headers and folder list. */
        public unowned string background;
        /** Lists, cards and fields. */
        public unowned string surface;
        public unowned string text;
        public unowned string accent;
        /** Text on the accent colour. */
        public unowned string on_accent;
    }

    /** The themes, light ones first. */
    public const Palette[] PALETTES = {
        // Translators: Name of a colour theme
        { "azure", N_("Azure"), false,
          "#edf2f9", "#ffffff", "#1c2a3d", "#1f6fd6", "#ffffff" },
        // Translators: Name of a colour theme
        { "emerald", N_("Emerald"), false,
          "#ebf5f0", "#ffffff", "#17332a", "#0f7f5b", "#ffffff" },
        // Translators: Name of a colour theme
        { "lavender", N_("Lavender"), false,
          "#f2effa", "#ffffff", "#2b2440", "#7450c8", "#ffffff" },
        // Translators: Name of a colour theme
        { "coral", N_("Coral"), false,
          "#fbf0ee", "#ffffff", "#3d2420", "#c9473a", "#ffffff" },
        // Translators: Name of a colour theme
        { "sand", N_("Sand"), false,
          "#f4eee2", "#fffdf8", "#3a3022", "#96600f", "#ffffff" },
        // Translators: Name of a colour theme
        { "graphite", N_("Graphite"), true,
          "#1f2023", "#2a2b2f", "#e6e6e8", "#7db0f5", "#10192a" },
        // Translators: Name of a colour theme
        { "night", N_("Night"), true,
          "#141c2b", "#1d2739", "#dfe7f5", "#5fa8ff", "#0b1626" },
        // Translators: Name of a colour theme
        { "forest", N_("Forest"), true,
          "#14211c", "#1d2d26", "#deebe4", "#4cc796", "#0a1f16" },
        // Translators: Name of a colour theme
        { "aubergine", N_("Aubergine"), true,
          "#211827", "#2d2235", "#ece2f2", "#cb95ea", "#25102f" }
    };

    private static InterfaceTheme? instance = null;

    /** Returns the shared instance. */
    public static InterfaceTheme get_default() {
        if (InterfaceTheme.instance == null) {
            InterfaceTheme.instance = new InterfaceTheme();
        }
        return InterfaceTheme.instance;
    }

    /** The chosen theme's identifier, or "" for the desktop's. */
    public string chosen {
        owned get { return this.settings.get_string(THEME_KEY); }
        set { this.settings.set_string(THEME_KEY, value); }
    }

    private GLib.Settings settings;
    private Gtk.CssProvider? provider = null;

    /** The scheme Geary uses with the desktop's theme. */
    private Hdy.ColorScheme desktop_scheme;


    private InterfaceTheme() {
        this.settings = new GLib.Settings(Application.Client.SCHEMA_ID);
        this.settings.changed[THEME_KEY].connect(apply);
        this.desktop_scheme = Hdy.StyleManager.get_default().color_scheme;

        // Handy goes back to the desktop's theme whenever it updates
        // its own style, so put ours back afterwards
        Gtk.Settings? gtk = Gtk.Settings.get_default();
        if (gtk != null) {
            gtk.notify["gtk-theme-name"].connect(() => {
                if (this.provider != null && gtk.gtk_theme_name != BASE_THEME) {
                    GLib.Idle.add(() => {
                        if (this.provider != null) {
                            set_base_theme(gtk);
                        }
                        return GLib.Source.REMOVE;
                    });
                }
            });
        }
    }

    /** Applies the chosen theme to the interface. */
    public void apply() {
        Gtk.Settings? gtk = Gtk.Settings.get_default();
        Gdk.Screen? screen = Gdk.Screen.get_default();
        if (gtk == null || screen == null) {
            return;
        }

        string id = this.chosen;
        foreach (var palette in PALETTES) {
            if (palette.id == id) {
                try {
                    var css = new Gtk.CssProvider();
                    css.load_from_data(build_css(palette));
                    remove_provider(screen);
                    // Handy owns the light or dark preference. Set it
                    // first, since it can also change the theme's name.
                    Hdy.StyleManager.get_default().color_scheme =
                        palette.dark ? Hdy.ColorScheme.FORCE_DARK
                                     : Hdy.ColorScheme.FORCE_LIGHT;
                    set_base_theme(gtk);
                    // Just above Geary's own style sheet
                    Gtk.StyleContext.add_provider_for_screen(
                        screen, css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 1
                    );
                    this.provider = css;
                } catch (GLib.Error err) {
                    warning("Could not apply theme %s: %s", id, err.message);
                }
                return;
            }
        }

        // The desktop's theme, or one that no longer exists
        if (this.provider != null) {
            remove_provider(screen);
            gtk.reset_property("gtk-theme-name");
            Hdy.StyleManager.get_default().color_scheme = this.desktop_scheme;
        }
    }

    /** Sets the theme name without letting Handy undo it. */
    private void set_base_theme(Gtk.Settings gtk) {
        if (gtk.gtk_theme_name == BASE_THEME) {
            return;
        }
        const GLib.SignalMatchType MATCH = ID | DETAIL;
        uint id = GLib.Signal.lookup("notify", typeof(Gtk.Settings));
        GLib.Quark detail = GLib.Quark.from_string("gtk-theme-name");
        GLib.SignalHandler.block_matched(gtk, MATCH, id, detail, null, null, null);
        gtk.gtk_theme_name = BASE_THEME;
        GLib.SignalHandler.unblock_matched(gtk, MATCH, id, detail, null, null, null);
    }

    private void remove_provider(Gdk.Screen screen) {
        if (this.provider != null) {
            Gtk.StyleContext.remove_provider_for_screen(screen, this.provider);
            this.provider = null;
        }
    }

    private string build_css(Palette palette) throws GLib.Error {
        GLib.Bytes template = GLib.resources_lookup_data(TEMPLATE, NONE);
        unowned uint8[] data = template.get_data();
        var css = new GLib.StringBuilder();
        css.append_printf("@define-color geary_bg %s;\n", palette.background);
        css.append_printf("@define-color geary_surface %s;\n", palette.surface);
        css.append_printf("@define-color geary_text %s;\n", palette.text);
        css.append_printf("@define-color geary_accent %s;\n", palette.accent);
        css.append_printf("@define-color geary_on_accent %s;\n", palette.on_accent);
        css.append_len((string) data, data.length);
        return css.str;
    }
}


/** A small picture of a theme, to choose it in the preferences. */
public class Components.ThemePreview : Gtk.DrawingArea {

    private const int WIDTH = 104;
    private const int HEIGHT = 66;

    private InterfaceTheme.Palette? palette;

    /** With a null palette, shows the desktop's own theme. */
    public ThemePreview(InterfaceTheme.Palette? palette) {
        this.palette = palette;
        set_size_request(WIDTH, HEIGHT);
        this.halign = Gtk.Align.CENTER;
        this.show();
    }

    public override bool draw(Cairo.Context cr) {
        double w = get_allocated_width();
        double h = get_allocated_height();
        rounded(cr, 0.5, 0.5, w - 1, h - 1, 8);
        cr.clip();

        if (this.palette != null) {
            draw_window(cr, w, h, this.palette);
        } else {
            // Half light, half dark: it follows the desktop
            InterfaceTheme.Palette light = {
                "", "", false,
                "#ebebed", "#ffffff", "#333338", "#8a8a92", "#ffffff"
            };
            InterfaceTheme.Palette dark = {
                "", "", true,
                "#2b2b2f", "#3a3a40", "#e8e8ec", "#a5a5ad", "#222226"
            };
            draw_window(cr, w, h, light);
            cr.move_to(w * 0.62, 0);
            cr.line_to(w, 0);
            cr.line_to(w, h);
            cr.line_to(w * 0.38, h);
            cr.close_path();
            cr.clip();
            draw_window(cr, w, h, dark);
        }

        cr.reset_clip();
        rounded(cr, 0.5, 0.5, w - 1, h - 1, 8);
        cr.set_source_rgba(0.5, 0.5, 0.5, 0.45);
        cr.set_line_width(1);
        cr.stroke();
        return true;
    }

    private void draw_window(Cairo.Context cr, double w, double h,
                             InterfaceTheme.Palette colors) {
        // Folder list
        source(cr, colors.background, 1);
        cr.paint();
        double side = w * 0.34;
        source(cr, colors.accent, 1);
        rounded(cr, 7, 12, side - 13, 7, 3.5);
        cr.fill();
        source(cr, colors.text, 0.35);
        for (int i = 1; i < 4; i++) {
            rounded(cr, 7, 13 + i * 12, side - 13 - i * 3, 4, 2);
            cr.fill();
        }

        // Conversation list, its first line selected
        source(cr, colors.surface, 1);
        rounded(cr, side, 7, w - side - 7, h - 14, 5);
        cr.fill();
        source(cr, colors.accent, 1);
        rounded(cr, side + 4, 11, w - side - 15, 14, 4);
        cr.fill();
        source(cr, colors.on_accent, 0.9);
        rounded(cr, side + 9, 16, (w - side) * 0.45, 4, 2);
        cr.fill();
        for (int i = 0; i < 2; i++) {
            source(cr, colors.text, 0.75);
            rounded(cr, side + 9, 31 + i * 13, (w - side) * 0.35, 3, 1.5);
            cr.fill();
            source(cr, colors.text, 0.3);
            rounded(cr, side + 9, 36 + i * 13, (w - side) * 0.6, 3, 1.5);
            cr.fill();
        }
    }

    private void source(Cairo.Context cr, string color, double alpha) {
        var rgba = Gdk.RGBA();
        rgba.parse(color);
        cr.set_source_rgba(rgba.red, rgba.green, rgba.blue, alpha);
    }

    private void rounded(Cairo.Context cr,
                         double x, double y, double w, double h, double r) {
        cr.new_sub_path();
        cr.arc(x + w - r, y + r, r, -Math.PI / 2, 0);
        cr.arc(x + w - r, y + h - r, r, 0, Math.PI / 2);
        cr.arc(x + r, y + h - r, r, Math.PI / 2, Math.PI);
        cr.arc(x + r, y + r, r, Math.PI, 3 * Math.PI / 2);
        cr.close_path();
    }
}
