/*
 * Local patch (geary-customized): smart mailboxes.
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later).  See the COPYING file in this distribution.
 */

/**
 * A list of saved searches shown below the folder list.
 *
 * Each smart mailbox is a name and a search query using Geary's search
 * syntax (for example `is:unread from:alice`). Activating one runs the
 * search in the current account. They are stored in the
 * `smart-mailboxes` GSettings key.
 */
public class Components.SmartMailboxes : Gtk.Box {

    public const string SMART_MAILBOXES_KEY = "smart-mailboxes";
    public const string SMART_MAILBOXES_INIT_KEY = "smart-mailboxes-initialized";

    /** Fired when a smart mailbox is clicked. */
    public signal void search_requested(string query);

    /** The unified mailbox of all unread email was chosen. */
    public signal void unified_requested();

    private const string UNIFIED_COLOR_KEY = "__unified_unread__";

    private GLib.Settings settings;
    private Gtk.ListBox list = new Gtk.ListBox();
    private Gtk.Revealer list_revealer = new Gtk.Revealer();
    private Gtk.Image expand_icon = new Gtk.Image();

    /** The search entry, used to pre-fill new smart mailboxes. */
    private Gtk.Entry? search_entry;

    public SmartMailboxes(GLib.Settings settings, Gtk.Entry? search_entry) {
        Object(orientation: Gtk.Orientation.VERTICAL, spacing: 0);
        this.settings = settings;
        this.search_entry = search_entry;
        get_style_context().add_class("geary-smart-mailboxes");

        add_defaults_once();

        // Header: expander + title + add button
        var header = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 4);
        header.margin_start = 6;
        header.margin_end = 6;
        header.margin_top = 6;
        header.margin_bottom = 2;

        var toggle = new Gtk.Button();
        toggle.relief = Gtk.ReliefStyle.NONE;
        toggle.can_focus = false;
        var toggle_box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 4);
        this.expand_icon.icon_name = "pan-down-symbolic";
        toggle_box.pack_start(this.expand_icon, false, false, 0);
        // Translators: Title of the saved searches section
        var title = new Gtk.Label(_("Smart Mailboxes"));
        title.xalign = 0;
        title.get_style_context().add_class("dim-label");
        toggle_box.pack_start(title, true, true, 0);
        toggle.add(toggle_box);
        toggle.clicked.connect(() => {
            bool reveal = !this.list_revealer.reveal_child;
            this.list_revealer.reveal_child = reveal;
            this.expand_icon.icon_name = reveal
                ? "pan-down-symbolic" : "pan-end-symbolic";
        });
        header.pack_start(toggle, true, true, 0);

        var add_button = new Gtk.Button.from_icon_name(
            "list-add-symbolic", Gtk.IconSize.BUTTON
        );
        add_button.relief = Gtk.ReliefStyle.NONE;
        add_button.can_focus = false;
        // Translators: Tooltip of the button adding a smart mailbox
        add_button.tooltip_text = _("Save a search as a smart mailbox");
        add_button.clicked.connect(on_add_clicked);
        header.pack_end(add_button, false, false, 0);

        pack_start(header, false, false, 0);

        this.list.selection_mode = Gtk.SelectionMode.NONE;
        this.list.activate_on_single_click = true;
        this.list.row_activated.connect((row) => {
            if (row.get_data<bool>("unified")) {
                unified_requested();
                return;
            }
            string? query = row.get_data<string>("query");
            if (query != null) {
                search_requested(normalize_query(query));
            }
        });
        this.list.get_style_context().add_class("sidebar");
        this.list_revealer.add(this.list);
        this.list_revealer.reveal_child = true;
        pack_start(this.list_revealer, false, false, 0);

        this.settings.changed[SMART_MAILBOXES_KEY].connect(reload);
        reload();
        show_all();
    }

    /**
     * Removes spaces typed after an operator, so that `from: alice`
     * becomes `from:alice`. With the space, the search bar treats
     * `from:` and `alice` as two plain words.
     */
    internal static string normalize_query(string query) {
        try {
            var regex = new GLib.Regex("\\b([A-Za-z_-]+):\\s+(?=\\S)");
            return regex.replace(query.strip(), -1, 0, "\\1:");
        } catch (GLib.RegexError err) {
            return query.strip();
        }
    }

    private void add_defaults_once() {
        if (this.settings.get_boolean(SMART_MAILBOXES_INIT_KEY)) {
            return;
        }
        var builder = new GLib.VariantBuilder(new GLib.VariantType("a(ss)"));
        // Translators: Name of a default smart mailbox
        builder.add("(ss)", _("Unread messages"), "is:unread");
        // Translators: Name of a default smart mailbox
        builder.add("(ss)", _("Starred messages"), "is:starred");
        this.settings.set_value(SMART_MAILBOXES_KEY, builder.end());
        this.settings.set_boolean(SMART_MAILBOXES_INIT_KEY, true);
    }

    private GLib.Variant[] load() {
        GLib.Variant[] items = {};
        GLib.Variant value = this.settings.get_value(SMART_MAILBOXES_KEY);
        for (size_t i = 0; i < value.n_children(); i++) {
            items += value.get_child_value(i);
        }
        return items;
    }

    private void save(GLib.Variant[] items) {
        var builder = new GLib.VariantBuilder(new GLib.VariantType("a(ss)"));
        foreach (var item in items) {
            builder.add_value(item);
        }
        this.settings.set_value(SMART_MAILBOXES_KEY, builder.end());
    }

    private void reload() {
        foreach (Gtk.Widget child in this.list.get_children()) {
            this.list.remove(child);
        }
        this.list.add(new_unified_row());
        int index = 0;
        foreach (var item in load()) {
            string name, query;
            item.get("(ss)", out name, out query);
            this.list.add(new_row(name, query, index));
            index++;
        }
        this.list.show_all();
    }

    /** The fixed first row: unread email of every account. */
    private Gtk.ListBoxRow new_unified_row() {
        var row = new Gtk.ListBoxRow();
        row.set_data<bool>("unified", true);
        // Translators: Tooltip of the unified mailbox in the sidebar
        row.tooltip_text = _("Unread email of all accounts together");

        var box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 6);
        box.margin_start = 12;
        box.margin_end = 6;
        box.margin_top = 2;
        box.margin_bottom = 2;

        var icon = new Gtk.Image();
        var colors = FolderColors.get_default();
        update_icon(icon, "mail-unread-symbolic", UNIFIED_COLOR_KEY);
        ulong handler = colors.changed.connect(() => {
            update_icon(icon, "mail-unread-symbolic", UNIFIED_COLOR_KEY);
        });
        icon.destroy.connect(() => { colors.disconnect(handler); });
        box.pack_start(icon, false, false, 0);

        // Translators: Name of the unified mailbox in the sidebar
        string name = _("All unread");
        var press = new Gtk.GestureMultiPress(row);
        press.button = Gdk.BUTTON_SECONDARY;
        press.pressed.connect(() => {
            var menu = colors.new_menu(this, UNIFIED_COLOR_KEY, name);
            menu.attach_to_widget(row, null);
            menu.popup_at_pointer(null);
        });
        row.set_data<Gtk.GestureMultiPress>("press-gesture", press);

        var label = new Gtk.Label(name);
        label.xalign = 0;
        label.ellipsize = Pango.EllipsizeMode.END;
        label.get_style_context().add_class("geary-unified-mailbox");
        box.pack_start(label, true, true, 0);

        row.add(box);
        return row;
    }

    private void update_icon(Gtk.Image icon, string icon_name, string key) {
        Gdk.Pixbuf? pixbuf = FolderColors.get_default().get_icon(
            icon_name, key, 16
        );
        if (pixbuf != null) {
            icon.set_from_pixbuf(pixbuf);
        } else {
            icon.set_from_icon_name(icon_name, Gtk.IconSize.MENU);
        }
    }

    private Gtk.ListBoxRow new_row(string name, string query, int index) {
        var row = new Gtk.ListBoxRow();
        row.set_data<string>("query", query);
        row.tooltip_text = query;

        var box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 6);
        box.margin_start = 12;
        box.margin_end = 6;
        box.margin_top = 2;
        box.margin_bottom = 2;

        var icon = new Gtk.Image();
        update_row_icon(icon, name);
        var colors = FolderColors.get_default();
        ulong handler = colors.changed.connect(() => {
            update_row_icon(icon, name);
        });
        icon.destroy.connect(() => { colors.disconnect(handler); });
        box.pack_start(icon, false, false, 0);

        // Right-click: choose the colour
        var press = new Gtk.GestureMultiPress(row);
        press.button = Gdk.BUTTON_SECONDARY;
        press.pressed.connect(() => {
            var menu = colors.new_menu(
                this, FolderColors.smart_mailbox_key(name), name
            );
            menu.attach_to_widget(row, null);
            menu.popup_at_pointer(null);
        });
        row.set_data<Gtk.GestureMultiPress>("press-gesture", press);

        var label = new Gtk.Label(name);
        label.xalign = 0;
        label.ellipsize = Pango.EllipsizeMode.END;
        box.pack_start(label, true, true, 0);

        var remove = new Gtk.Button.from_icon_name(
            "window-close-symbolic", Gtk.IconSize.MENU
        );
        remove.relief = Gtk.ReliefStyle.NONE;
        remove.can_focus = false;
        // Translators: Tooltip of the button removing a smart mailbox
        remove.tooltip_text = _("Remove this smart mailbox");
        remove.get_style_context().add_class("geary-smart-mailbox-remove");
        remove.clicked.connect(() => { remove_at(index); });
        box.pack_end(remove, false, false, 0);

        row.add(box);
        return row;
    }

    private void update_row_icon(Gtk.Image icon, string name) {
        Gdk.Pixbuf? pixbuf = FolderColors.get_default().get_icon(
            "folder-saved-search-symbolic",
            FolderColors.smart_mailbox_key(name),
            16
        );
        if (pixbuf != null) {
            icon.set_from_pixbuf(pixbuf);
        } else {
            icon.set_from_icon_name(
                "folder-saved-search-symbolic", Gtk.IconSize.MENU
            );
        }
    }

    private void remove_at(int index) {
        GLib.Variant[] kept = {};
        GLib.Variant[] items = load();
        for (int i = 0; i < items.length; i++) {
            if (i != index) {
                kept += items[i];
            }
        }
        save(kept);
    }

    private void update_save_sensitivity(Gtk.Widget save_button,
                                         Gtk.Entry name_entry,
                                         Gtk.Entry query_entry) {
        save_button.sensitive =
            name_entry.text.strip() != "" && query_entry.text.strip() != "";
    }

    private void on_add_clicked() {
        var dialog = new Gtk.Dialog.with_buttons(
            // Translators: Title of the dialog adding a smart mailbox
            _("New Smart Mailbox"),
            get_toplevel() as Gtk.Window,
            Gtk.DialogFlags.MODAL | Gtk.DialogFlags.DESTROY_WITH_PARENT |
            Gtk.DialogFlags.USE_HEADER_BAR,
            _("_Cancel"), Gtk.ResponseType.CANCEL,
            // Translators: Button saving a smart mailbox
            _("_Save"), Gtk.ResponseType.OK
        );
        dialog.set_default_response(Gtk.ResponseType.OK);

        var grid = new Gtk.Grid();
        grid.row_spacing = 6;
        grid.column_spacing = 12;
        grid.margin = 18;

        // Translators: Label in the new smart mailbox dialog
        var name_label = new Gtk.Label.with_mnemonic(_("_Name"));
        name_label.xalign = 1;
        var name_entry = new Gtk.Entry();
        name_entry.activates_default = true;
        name_entry.hexpand = true;
        name_label.mnemonic_widget = name_entry;

        // Translators: Label in the new smart mailbox dialog
        var query_label = new Gtk.Label.with_mnemonic(_("_Search"));
        query_label.xalign = 1;
        var query_entry = new Gtk.Entry();
        query_entry.activates_default = true;
        query_entry.text = (this.search_entry != null)
            ? this.search_entry.text.strip() : "";
        query_entry.placeholder_text = "is:unread from:alice";
        query_label.mnemonic_widget = query_entry;

        var help = new Gtk.Label(
            // Translators: Help text in the new smart mailbox dialog
            _("Use the same syntax as the search bar, for example: is:unread, is:starred, from:, to:, subject:, attachment:")
        );
        help.wrap = true;
        help.max_width_chars = 45;
        help.xalign = 0;
        help.get_style_context().add_class("dim-label");

        grid.attach(name_label, 0, 0);
        grid.attach(name_entry, 1, 0);
        grid.attach(query_label, 0, 1);
        grid.attach(query_entry, 1, 1);
        grid.attach(help, 1, 2);
        dialog.get_content_area().add(grid);

        var save_button = dialog.get_widget_for_response(Gtk.ResponseType.OK);
        save_button.get_style_context().add_class("suggested-action");
        name_entry.changed.connect(() => {
            update_save_sensitivity(save_button, name_entry, query_entry);
        });
        query_entry.changed.connect(() => {
            update_save_sensitivity(save_button, name_entry, query_entry);
        });
        update_save_sensitivity(save_button, name_entry, query_entry);

        dialog.show_all();
        name_entry.grab_focus();
        dialog.response.connect((response) => {
            if (response == Gtk.ResponseType.OK) {
                GLib.Variant[] items = load();
                items += new GLib.Variant(
                    "(ss)",
                    name_entry.text.strip(),
                    normalize_query(query_entry.text)
                );
                save(items);
            }
            dialog.destroy();
        });
    }

}
