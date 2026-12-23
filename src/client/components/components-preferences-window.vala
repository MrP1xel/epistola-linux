/*
 * Copyright 2016 Software Freedom Conservancy Inc.
 * Copyright 2019 Michael Gratton <mike@vee.net>
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

public class Components.PreferencesWindow : Hdy.PreferencesWindow {


    private const string ACTION_CLOSE = "preferences-close";

    private const ActionEntry[] WINDOW_ACTIONS = {
        { Action.Window.CLOSE, on_close },
        { ACTION_CLOSE, on_close },
    };

    private class PluginRow : Hdy.ActionRow {

        private Peas.PluginInfo plugin;
        private Application.PluginManager plugins;
        private Gtk.Switch sw = new Gtk.Switch();


        public PluginRow(Peas.PluginInfo plugin,
                         Application.PluginManager plugins) {
            this.plugin = plugin;
            this.plugins = plugins;

            this.sw.active = plugin.is_loaded();
            this.sw.notify["active"].connect_after(() => update_plugin());
            this.sw.valign = CENTER;

            this.title = plugin.get_name();
            this.subtitle = plugin.get_description();
            this.activatable_widget = this.sw;
            this.add(this.sw);

            plugins.plugin_activated.connect((info) => {
                    if (this.plugin == info) {
                        this.sw.active = true;
                    }
                });
            plugins.plugin_deactivated.connect((info) => {
                    if (this.plugin == info) {
                        this.sw.active = false;
                    }
                });
            plugins.plugin_error.connect((info) => {
                    if (this.plugin == info) {
                        this.sw.active = false;
                        this.sw.sensitive = false;
                    }
                });
        }

        private void update_plugin() {
            if (this.sw.active && !this.plugin.is_loaded()) {
                bool loaded = false;
                try {
                    loaded = this.plugins.load_optional(this.plugin);
                } catch (GLib.Error err) {
                    warning(
                        "Plugin %s not able to be loaded: %s",
                        plugin.get_name(), err.message
                    );
                }
                if (!loaded) {
                    this.sw.active = false;
                }
            } else if (!sw.active && this.plugin.is_loaded()) {
                bool unloaded = false;
                try {
                    unloaded = this.plugins.unload_optional(this.plugin);
                } catch (GLib.Error err) {
                    warning(
                        "Plugin %s not able to be loaded: %s",
                        plugin.get_name(), err.message
                    );
                }
                if (!unloaded) {
                    this.sw.active = true;
                }
            }
        }

    }


    public static void add_accelerators(Application.Client app) {
        app.add_window_accelerators(ACTION_CLOSE, { "Escape" } );
    }


    /** Returns the window's associated client application instance. */
    public new Application.Client? application {
        get { return (Application.Client) base.get_application(); }
        set { base.set_application(value); }
    }

    private Application.PluginManager plugins;


    public PreferencesWindow(Application.MainWindow parent,
                             Application.PluginManager plugins) {
        Object(
            application: parent.application,
            default_width: 800,
            default_height: 600,
            transient_for: parent
        );
        this.plugins = plugins;

        add_general_pane();
        // Local patch (geary-customized): signatures
        this.signatures_page = new SignaturesPage(parent.application);
        add(this.signatures_page);
        add_plugin_pane();
    }

    private SignaturesPage signatures_page;

    /** Shows the page of signatures. */
    public void show_signatures() {
        var stack = this.signatures_page.get_parent() as Gtk.Stack;
        if (stack != null) {
            stack.visible_child = this.signatures_page;
        }
    }

    private void add_general_pane() {
        var autoselect = new Gtk.Switch();
        autoselect.valign = CENTER;

        var autoselect_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        autoselect_row.title = _("_Automatically select next message");
        autoselect_row.use_underline = true;
        autoselect_row.activatable_widget = autoselect;
        autoselect_row.add(autoselect);

        var display_preview = new Gtk.Switch();
        display_preview.valign = CENTER;

        var display_preview_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        display_preview_row.title = _("_Display conversation preview");
        display_preview_row.use_underline = true;
        display_preview_row.activatable_widget = display_preview;
        display_preview_row.add(display_preview);

        var single_key_shortucts = new Gtk.Switch();
        single_key_shortucts.valign = CENTER;

        var single_key_shortucts_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        single_key_shortucts_row.title = _("Use _single key email shortcuts");
        single_key_shortucts_row.tooltip_text = _(
            "Enable keyboard shortcuts for email actions that do not require pressing <Ctrl>"
        );
        single_key_shortucts_row.use_underline = true;
        single_key_shortucts_row.activatable_widget = single_key_shortucts;
        single_key_shortucts_row.add(single_key_shortucts);

        var startup_notifications = new Gtk.Switch();
        startup_notifications.valign = CENTER;

        var startup_notifications_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        startup_notifications_row.title = _("_Watch for new mail when closed");
        startup_notifications_row.use_underline = true;
        /// Translators: Preferences tooltip
        startup_notifications_row.tooltip_text = _(
            "Epistola will keep running after all windows are closed"
        );
        startup_notifications_row.activatable_widget = startup_notifications;
        startup_notifications_row.add(startup_notifications);

        var trust_images = new Gtk.Switch();
        trust_images.valign = CENTER;

        var trust_images_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        trust_images_row.title = _("_Always load images");
        trust_images_row.use_underline = true;
        trust_images_row.activatable_widget = trust_images;
        trust_images_row.add(trust_images);

        var group = new Hdy.PreferencesGroup();
        /// Translators: Preferences group title
        //group.title = _("General");
        /// Translators: Preferences group description
        //group.description = _("General application preferences");
        group.add(autoselect_row);
        group.add(display_preview_row);
        group.add(single_key_shortucts_row);
        group.add(startup_notifications_row);
        group.add(trust_images_row);

        var page = new Hdy.PreferencesPage();
        /// Translators: Preferences page title
        page.title = _("Preferences");
        page.icon_name = "preferences-other-symbolic";
        page.add(group);
        // Local patch (geary-customized): font, videos and maps
        page.add(new_theme_group());
        page.add(new_font_group());
        page.add(new_media_group());
        page.show_all();

        add(page);

        GLib.SimpleActionGroup window_actions = new GLib.SimpleActionGroup();
        window_actions.add_action_entries(WINDOW_ACTIONS, this);
        insert_action_group(Action.Window.GROUP_NAME, window_actions);

        Application.Client? application = this.application;
        if (application != null) {
            Application.Configuration config = application.config;
            config.bind(
                Application.Configuration.AUTOSELECT_KEY,
                autoselect,
                "state"
            );
            config.bind(
                Application.Configuration.DISPLAY_PREVIEW_KEY,
                display_preview,
                "state"
            );
            config.bind(
                Application.Configuration.SINGLE_KEY_SHORTCUTS,
                single_key_shortucts,
                "state"
            );
            config.bind(
                Application.Configuration.RUN_IN_BACKGROUND_KEY,
                startup_notifications,
                "state"
            );
            config.bind_with_mapping(
                Application.Configuration.IMAGES_TRUSTED_DOMAINS,
                trust_images,
                "state",
                (GLib.SettingsBindGetMappingShared) settings_trust_images_getter,
                (GLib.SettingsBindSetMappingShared) settings_trust_images_setter
            );
        }
    }

    // ---------------------------------------------------------------
    //  Local patch (geary-customized): colour theme
    // ---------------------------------------------------------------

    private Hdy.PreferencesGroup new_theme_group() {
        var flow = new Gtk.FlowBox();
        flow.selection_mode = NONE;
        flow.homogeneous = true;
        flow.min_children_per_line = 2;
        flow.max_children_per_line = 5;
        flow.row_spacing = 6;
        flow.column_spacing = 6;

        /// Translators: Colour theme choice, the theme of the desktop
        var first = new_theme_button(null, "", _("Desktop theme"), null);
        flow.add(first);
        foreach (var palette in InterfaceTheme.PALETTES) {
            flow.add(
                new_theme_button(palette, palette.id, _(palette.name), first)
            );
        }
        foreach (var child in flow.get_children()) {
            child.can_focus = false;
        }

        var group = new Hdy.PreferencesGroup();
        /// Translators: Preferences group title
        group.title = _("Colour theme");
        /// Translators: Preferences group description
        group.description = _("Colours of Epistola's interface, applied straight away.");
        group.add(flow);
        return group;
    }

    private Gtk.RadioButton new_theme_button(InterfaceTheme.Palette? palette,
                                             string id,
                                             string name,
                                             Gtk.RadioButton? first) {
        var themes = InterfaceTheme.get_default();
        var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 6);
        box.add(new ThemePreview(palette));
        box.add(new Gtk.Label(name));

        var button = new Gtk.RadioButton.from_widget(first);
        button.set_mode(false);
        button.get_style_context().add_class("flat");
        button.get_style_context().add_class("geary-theme-choice");
        button.add(box);
        button.active = (themes.chosen == id);
        button.toggled.connect(() => {
            if (button.active) {
                themes.chosen = id;
            }
        });
        return button;
    }

    // ---------------------------------------------------------------
    //  Local patch (geary-customized): font
    // ---------------------------------------------------------------

    private const string OTHER_FONT_ID = "\x01other";

    private Gtk.ComboBoxText font_combo;
    private Hdy.ActionRow font_row;
    private Hdy.ActionRow download_row;
    private Gtk.Entry download_entry;
    private Gtk.Button download_button;
    private bool updating_font_combo = false;

    private Hdy.PreferencesGroup new_media_group() {
        var embed = new Gtk.Switch();
        embed.valign = CENTER;
        var embed_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        embed_row.title = _("Show _videos and maps in emails");
        /// Translators: Preferences row description
        embed_row.subtitle = _("YouTube videos and Google Maps maps linked from an email appear under its text.");
        embed_row.use_underline = true;
        embed_row.activatable_widget = embed;
        embed_row.add(embed);

        var autoload = new Gtk.Switch();
        autoload.valign = CENTER;
        var autoload_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        autoload_row.title = _("_Load them when the email opens");
        /// Translators: Preferences row description
        autoload_row.subtitle = _("Otherwise a button loads each one. Loading contacts YouTube or Google, like remote images do.");
        autoload_row.use_underline = true;
        autoload_row.activatable_widget = autoload;
        autoload_row.add(autoload);

        Application.Client? app = this.application;
        if (app != null) {
            var settings = app.config.settings;
            settings.bind("embed-media", embed, "active", DEFAULT);
            settings.bind("embed-media-autoload", autoload, "active", DEFAULT);
        }
        embed.bind_property("active", autoload_row, "sensitive", SYNC_CREATE);

        var group = new Hdy.PreferencesGroup();
        /// Translators: Preferences group title
        group.title = _("Videos and Maps");
        group.add(embed_row);
        group.add(autoload_row);
        return group;
    }

    private Hdy.PreferencesGroup new_font_group() {
        var fonts = FontSettings.get_default();

        // Family
        this.font_combo = new Gtk.ComboBoxText();
        this.font_combo.valign = CENTER;
        this.font_combo.changed.connect(on_font_combo_changed);
        fill_font_combo();

        this.font_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        this.font_row.title = _("_Font");
        this.font_row.use_underline = true;
        this.font_row.activatable_widget = this.font_combo;
        this.font_row.add(this.font_combo);
        update_font_row_subtitle();

        // Size
        var size_combo = new Gtk.ComboBoxText();
        size_combo.valign = CENTER;
        /// Translators: Preferences choice, the font size of the desktop
        size_combo.append("0", _("Desktop size"));
        foreach (int points in new int[] { 9, 10, 11, 12, 13, 14, 16, 18, 20 }) {
            size_combo.append(points.to_string(), points.to_string());
        }
        if (!size_combo.set_active_id(fonts.size.to_string())) {
            size_combo.append(fonts.size.to_string(), fonts.size.to_string());
            size_combo.set_active_id(fonts.size.to_string());
        }
        size_combo.changed.connect(() => {
            fonts.size = int.parse(size_combo.get_active_id() ?? "0");
        });

        var size_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        size_row.title = _("_Size");
        size_row.use_underline = true;
        size_row.activatable_widget = size_combo;
        size_row.add(size_combo);

        // Download any font from Google Fonts
        this.download_entry = new Gtk.Entry();
        this.download_entry.valign = CENTER;
        /// Translators: Placeholder of the font download field
        this.download_entry.placeholder_text = _("Font name, e.g. Poppins");
        this.download_entry.activate.connect(on_download_clicked);

        /// Translators: Button downloading a font
        this.download_button = new Gtk.Button.with_label(_("Download"));
        this.download_button.valign = CENTER;
        this.download_button.clicked.connect(on_download_clicked);

        this.download_row = new Hdy.ActionRow();
        /// Translators: Preferences label
        this.download_row.title = _("Download from _Google Fonts");
        this.download_row.use_underline = true;
        reset_download_subtitle();
        this.download_row.activatable_widget = this.download_entry;
        this.download_row.add(this.download_entry);
        this.download_row.add(this.download_button);

        var group = new Hdy.PreferencesGroup();
        /// Translators: Preferences group title
        group.title = _("Font");
        /// Translators: Preferences group description
        group.description = _(
            "Used by the interface and by emails that don't choose their own font."
        );
        group.add(this.font_row);
        group.add(size_row);
        group.add(this.download_row);
        return group;
    }

    private void reset_download_subtitle() {
        /// Translators: Preferences row description
        this.download_row.subtitle = _(
            "Any font of fonts.google.com, by its name. Only Google Fonts is contacted, when you click."
        );
    }

    private void fill_font_combo() {
        var fonts = FontSettings.get_default();
        this.updating_font_combo = true;
        this.font_combo.remove_all();
        /// Translators: Preferences choice, the font of the desktop
        this.font_combo.append("", _("Desktop font"));
        string current = fonts.family;
        bool current_listed = (current == "");
        foreach (string name in FontSettings.SUGGESTED) {
            string label = name;
            if (!fonts.is_installed(name)) {
                /// Translators: Font choice not yet installed, %s is its name
                label = _("%s (download)").printf(name);
            }
            this.font_combo.append(name, label);
            if (name == current) {
                current_listed = true;
            }
        }
        if (!current_listed) {
            this.font_combo.append(current, current);
        }
        /// Translators: Preferences choice opening the font chooser
        this.font_combo.append(OTHER_FONT_ID, _("Other installed font…"));
        this.font_combo.set_active_id(current);
        this.updating_font_combo = false;
    }

    private void update_font_row_subtitle() {
        string current = FontSettings.get_default().family;
        if (current == "") {
            /// Translators: Preferences row description
            this.font_row.subtitle = _("The font of the desktop");
        } else {
            this.font_row.subtitle = current;
        }
    }

    private void on_font_combo_changed() {
        if (this.updating_font_combo) {
            return;
        }
        var fonts = FontSettings.get_default();
        string? id = this.font_combo.get_active_id();
        if (id == null) {
            return;
        }
        if (id == OTHER_FONT_ID) {
            choose_installed_font();
        } else if (id == "" || fonts.is_installed(id)) {
            set_font(id);
        } else {
            download_font(id);
        }
    }

    private void set_font(string family) {
        FontSettings.get_default().family = family;
        fill_font_combo();
        update_font_row_subtitle();
    }

    private void choose_installed_font() {
        /// Translators: Title of the font chooser dialog
        var dialog = new Gtk.FontChooserDialog(_("Choose a font"), this);
        dialog.level = Gtk.FontChooserLevel.FAMILY;
        string current = FontSettings.get_default().family;
        if (current != "") {
            dialog.font = current;
        }
        dialog.response.connect((response) => {
            Pango.FontFamily? chosen = dialog.get_font_family();
            if (response == Gtk.ResponseType.OK && chosen != null) {
                set_font(chosen.get_name());
            } else {
                fill_font_combo();
            }
            dialog.destroy();
        });
        dialog.show();
    }

    private void on_download_clicked() {
        string name = this.download_entry.text.strip();
        if (name != "") {
            download_font(name);
        }
    }

    private void download_font(string family) {
        this.font_combo.sensitive = false;
        this.download_entry.sensitive = false;
        this.download_button.sensitive = false;
        /// Translators: Shown while a font downloads, %s is its name
        this.download_row.subtitle = _("Downloading “%s”…").printf(family);

        FontSettings.get_default().download.begin(
            family, null,
            (obj, res) => {
                try {
                    FontSettings.get_default().download.end(res);
                    this.download_entry.text = "";
                    reset_download_subtitle();
                    // Fontconfig may take a moment to list it
                    GLib.Timeout.add(500, () => {
                        set_font(family);
                        return GLib.Source.REMOVE;
                    });
                } catch (GLib.Error err) {
                    this.download_row.subtitle = err.message;
                    fill_font_combo();
                }
                this.font_combo.sensitive = true;
                this.download_entry.sensitive = true;
                this.download_button.sensitive = true;
            }
        );
    }

    private void add_plugin_pane() {
        var group = new Hdy.PreferencesGroup();
        /// Translators: Preferences group title
        //group.title = _("Plugins");
        /// Translators: Preferences group description
        //group.description = _("Optional features for Geary");

        Application.Client? application = this.application;
        if (application != null) {
            foreach (Peas.PluginInfo plugin in
                     this.plugins.get_optional_plugins()) {
                group.add(new PluginRow(plugin, this.plugins));
            }
        }

        var page = new Hdy.PreferencesPage();
        /// Translators: Preferences page title
        page.title = _("Plugins");
        page.icon_name = "application-x-addon-symbolic";
        page.add(group);
        page.show_all();

        add(page);
    }

    private void on_close() {
        close();
    }

    private static bool settings_trust_images_getter(GLib.Value value, GLib.Variant variant, void* user_data) {
        var domains = variant.get_strv();
        value.set_boolean(domains.length > 0 && domains[0] == "*");
        return true;
    }

    private static GLib.Variant settings_trust_images_setter(GLib.Value value, GLib.VariantType expected_type, void* user_data) {
        var trusted = value.get_boolean();
        string[] values = {};
        if (trusted)
            values += "*";
        return new GLib.Variant.strv(values);
    }
}
