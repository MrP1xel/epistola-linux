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


    /** A smart mailbox was chosen, by name. */
    public signal void mailbox_requested(string name);

    /** The unified mailbox of all unread email was chosen. */
    public signal void unified_requested();

    /** The mailbox of parcels was chosen. */
    public signal void parcels_requested();

    /**
     * Local patch (geary-customized): fired whenever the list of
     * smart mailboxes, or their order, changes, so the counts can be
     * recomputed for the new set of rows.
     */
    public signal void entries_changed();

    private const string UNIFIED_COLOR_KEY = "__unified_unread__";
    private const string PARCELS_COLOR_KEY = "__parcels__";

    // Rows above the saved searches, which can't be moved
    private const int FIXED_ROWS = 2;

    private GLib.Settings settings;
    private Gtk.ListBox list = new Gtk.ListBox();
    private Gtk.Revealer list_revealer = new Gtk.Revealer();
    private Gtk.Image expand_icon = new Gtk.Image();

    // Local patch (geary-customized): counts of the unified mailbox row
    private Gtk.Label unified_total_label;
    private Gtk.Label unified_unread_label;
    private Gtk.Label parcels_label;

    /** The search entry, used to pre-fill new smart mailboxes. */
    private Gtk.Entry? search_entry;

    public SmartMailboxes(GLib.Settings settings, Gtk.Entry? search_entry) {
        Object(orientation: Gtk.Orientation.VERTICAL, spacing: 0);
        this.settings = settings;
        this.search_entry = search_entry;
        get_style_context().add_class("geary-smart-mailboxes");

        add_defaults_once();

        // Header: expander + title + add button, in line with the
        // titles of the folder list above
        var header = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 0);
        header.get_style_context().add_class("geary-smart-header");

        var toggle = new Gtk.Button();
        toggle.relief = Gtk.ReliefStyle.NONE;
        toggle.can_focus = false;
        toggle.get_style_context().add_class("geary-smart-toggle");
        var toggle_box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 6);
        this.expand_icon.icon_name = "pan-down-symbolic";
        toggle_box.pack_start(this.expand_icon, false, false, 0);
        // Translators: Title of the saved searches section
        var title = new Gtk.Label(_("Smart Mailboxes"));
        title.xalign = 0;
        title.ellipsize = Pango.EllipsizeMode.END;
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
        add_button.valign = Gtk.Align.CENTER;
        add_button.get_style_context().add_class("geary-smart-add");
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
            if (row.get_data<bool>("parcels")) {
                parcels_requested();
                return;
            }
            string? name = row.get_data<string>("name");
            if (name != null) {
                mailbox_requested(name);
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
        this.list.add(new_parcels_row());
        int index = 0;
        foreach (var item in load()) {
            string name, query;
            item.get("(ss)", out name, out query);
            this.list.add(new_row(name, query, index));
            index++;
        }
        this.list.show_all();
        set_active(this.active_name, this.active_unified, this.active_parcels);
        // The unified row was rebuilt too: put its count back
        set_unified_counts(this.unified_total, this.unified_unread);
        set_parcels_count(this.parcels_count);
        entries_changed();
    }

    /**
     * Local patch (geary-customized): the saved smart mailboxes, in
     * their current order, for whoever computes their counts.
     */
    public GLib.Variant[] get_entries() {
        return load();
    }

    /** Sets the total and unread counts shown for the unified mailbox. */
    public void set_unified_counts(int total, int unread) {
        this.unified_total = total;
        this.unified_unread = unread;
        set_row_counts(this.unified_total_label, this.unified_unread_label, total, unread);
        // Only the unread count makes sense for this mailbox
        this.unified_total_label.hide();
    }

    /** Sets the number of parcels on their way. */
    public void set_parcels_count(int count) {
        this.parcels_count = count;
        this.parcels_label.label = count.to_string();
        this.parcels_label.visible = (count > 0);
    }

    /**
     * Highlights the mailbox being shown: a smart mailbox by name,
     * the unified one, the parcels, or none.
     */
    public void set_active(string? name, bool unified, bool parcels) {
        // Compare with our own copy: the argument may be the previous
        // value of the field, which this assignment frees
        this.active_name = name;
        this.active_unified = unified;
        this.active_parcels = parcels;
        foreach (Gtk.Widget child in this.list.get_children()) {
            bool active = child.get_data<bool>("unified")
                ? unified
                : child.get_data<bool>("parcels")
                ? parcels
                : (this.active_name != null &&
                   child.get_data<string>("name") == this.active_name);
            var style = child.get_style_context();
            if (active) {
                style.add_class("geary-active");
            } else {
                style.remove_class("geary-active");
            }
        }
    }

    private string? active_name = null;
    private bool active_unified = false;
    private bool active_parcels = false;
    private int parcels_count = 0;
    private int unified_total = -1;
    private int unified_unread = -1;

    /** Clears every count, for example while no account is selected. */
    public void clear_mailbox_counts() {
        foreach (Gtk.Widget child in this.list.get_children()) {
            var row = child as Gtk.ListBoxRow;
            if (row != null && !row.get_data<bool>("unified")) {
                set_row_counts(
                    row.get_data<Gtk.Label>("total_label"),
                    row.get_data<Gtk.Label>("unread_label"),
                    -1, -1
                );
            }
        }
    }

    /** Sets the total and unread counts shown for one smart mailbox. */
    public void set_mailbox_counts(string name, int total, int unread) {
        foreach (Gtk.Widget child in this.list.get_children()) {
            var row = child as Gtk.ListBoxRow;
            if (row != null && row.get_data<string>("name") == name) {
                set_row_counts(
                    row.get_data<Gtk.Label>("total_label"),
                    row.get_data<Gtk.Label>("unread_label"),
                    total, unread
                );
                row.tooltip_text = _("%s, %s").printf(
                    ngettext("%d message", "%d messages", total).printf(total),
                    ngettext("%d unread", "%d unread", unread).printf(unread)
                );
                // A mailbox of unread email has only one number: its
                // total is that same number, going down as email is read
                if (shows_only_unread(row.get_data<string>("query"))) {
                    row.get_data<Gtk.Label>("total_label").hide();
                }
            }
        }
    }

    private bool shows_only_unread(string query) {
        foreach (string term in normalize_query(query).split(" ")) {
            if (term.down() == "is:unread") {
                return true;
            }
        }
        return false;
    }

    private void set_row_counts(Gtk.Label? total_label, Gtk.Label? unread_label,
                                int total, int unread) {
        if (total_label == null || unread_label == null) {
            return;
        }
        if (total < 0) {
            total_label.hide();
            unread_label.hide();
            return;
        }
        total_label.set_text(total.to_string());
        total_label.show();
        if (unread > 0) {
            unread_label.set_text(unread.to_string());
            unread_label.show();
        } else {
            unread_label.hide();
        }
    }

    /** The fixed first row: unread email of every account. */
    private Gtk.ListBoxRow new_unified_row() {
        Gtk.Box counts = new_counts_box();
        this.unified_total_label = counts.get_data<Gtk.Label>("total");
        this.unified_unread_label = counts.get_data<Gtk.Label>("unread");
        return new_fixed_row(
            "unified",
            // Translators: Name of the unified mailbox in the sidebar
            _("All unread"),
            // Translators: Tooltip of the unified mailbox in the sidebar
            _("Unread email of all accounts together"),
            "mail-unread-symbolic", UNIFIED_COLOR_KEY, counts
        );
    }

    /** The fixed second row: parcels of every account. */
    private Gtk.ListBoxRow new_parcels_row() {
        Gtk.Box counts = new_counts_box();
        this.parcels_label = counts.get_data<Gtk.Label>("unread");
        return new_fixed_row(
            "parcels",
            // Translators: Name of the mailbox of parcels in the sidebar
            _("Parcels"),
            // Translators: Tooltip of the mailbox of parcels
            _("Deliveries announced by Amazon and carriers"),
            "package-x-generic-symbolic", PARCELS_COLOR_KEY, counts
        );
    }

    /** A row above the saved searches, which can't be moved. */
    private Gtk.ListBoxRow new_fixed_row(string type,
                                         string name,
                                         string tooltip,
                                         string icon_name,
                                         string color_key,
                                         Gtk.Box counts) {
        var row = new Gtk.ListBoxRow();
        row.set_data<bool>(type, true);
        row.tooltip_text = tooltip;

        var box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 8);

        var icon = new Gtk.Image();
        var colors = FolderColors.get_default();
        update_icon(icon, icon_name, color_key);
        ulong handler = colors.changed.connect(() => {
            update_icon(icon, icon_name, color_key);
        });
        icon.destroy.connect(() => { colors.disconnect(handler); });
        box.pack_start(icon, false, false, 0);

        var press = new Gtk.GestureMultiPress(row);
        press.button = Gdk.BUTTON_SECONDARY;
        press.pressed.connect(() => {
            var menu = colors.new_menu(this, color_key, name);
            menu.attach_to_widget(row, null);
            menu.popup_at_pointer(null);
        });
        row.set_data<Gtk.GestureMultiPress>("press-gesture", press);

        var label = new Gtk.Label(name);
        label.xalign = 0;
        label.ellipsize = Pango.EllipsizeMode.END;
        box.pack_start(label, true, true, 0);

        box.pack_end(counts, false, false, 0);

        row.add(box);
        return row;
    }

    /**
     * Local patch (geary-customized): the pair of labels used to show
     * a mailbox's total and unread message counts: a plain number,
     * and a small coloured pill shown only when there is unread mail.
     */
    private Gtk.Box new_counts_box() {
        var counts = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 4);

        var total = new Gtk.Label(null);
        total.get_style_context().add_class("geary-smart-mailbox-total");
        total.valign = Gtk.Align.CENTER;
        total.no_show_all = true;
        counts.pack_start(total, false, false, 0);
        counts.set_data<Gtk.Label>("total", total);

        var unread = new Gtk.Label(null);
        unread.get_style_context().add_class("geary-bubble");
        unread.valign = Gtk.Align.CENTER;
        unread.no_show_all = true;
        counts.pack_start(unread, false, false, 0);
        counts.set_data<Gtk.Label>("unread", unread);

        return counts;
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
        row.set_data<string>("name", name);
        row.set_data<string>("query", query);

        var box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 8);

        var icon = new Gtk.Image();
        update_icon(icon, icon_for(query), FolderColors.smart_mailbox_key(name));
        var colors = FolderColors.get_default();
        ulong handler = colors.changed.connect(() => {
            update_icon(icon, icon_for(query), FolderColors.smart_mailbox_key(name));
        });
        icon.destroy.connect(() => { colors.disconnect(handler); });
        box.pack_start(icon, false, false, 0);

        // Right-click: choose the colour, or remove it
        var press = new Gtk.GestureMultiPress(row);
        press.button = Gdk.BUTTON_SECONDARY;
        press.pressed.connect(() => {
            var menu = colors.new_menu(
                this, FolderColors.smart_mailbox_key(name), name
            );
            var remove = new Gtk.MenuItem.with_label(
                // Translators: Menu item removing a smart mailbox
                _("Remove this smart mailbox")
            );
            remove.activate.connect(() => { remove_at(index); });
            menu.append(remove);
            menu.show_all();
            menu.attach_to_widget(row, null);
            menu.popup_at_pointer(null);
        });
        row.set_data<Gtk.GestureMultiPress>("press-gesture", press);

        var label = new Gtk.Label(name);
        label.xalign = 0;
        label.ellipsize = Pango.EllipsizeMode.END;
        box.pack_start(label, true, true, 0);

        var counts = new_counts_box();
        row.set_data<Gtk.Label>("total_label", counts.get_data<Gtk.Label>("total"));
        row.set_data<Gtk.Label>("unread_label", counts.get_data<Gtk.Label>("unread"));
        box.pack_end(counts, false, false, 0);

        // A list box row has no window of its own, so it cannot
        // start a drag: an event box around its contents does
        var handle = new Gtk.EventBox();
        handle.add(box);
        setup_drag(row, handle);
        row.add(handle);
        return row;
    }

    /**
     * Local patch (geary-customized): drag and drop reordering of
     * the smart mailboxes (the unified mailbox row is fixed and
     * never a drag source).
     */
    private const Gtk.TargetEntry[] DRAG_TARGETS = {
        { "GEARY_SMART_MAILBOX_ROW", Gtk.TargetFlags.SAME_APP, 0 }
    };

    private bool drag_dest_wired = false;

    private void setup_drag(Gtk.ListBoxRow row, Gtk.EventBox handle) {
        Gtk.drag_source_set(
            handle, Gdk.ModifierType.BUTTON1_MASK, DRAG_TARGETS, Gdk.DragAction.MOVE
        );
        handle.drag_begin.connect((context) => {
            var icon = Sidebar.Tree.drag_icon(
                row, row.get_data<string>("name")
            );
            Gtk.drag_set_icon_surface(context, icon);
        });
        handle.drag_data_get.connect((widget, context, data, info, time) => {
            int from_index = row.get_index() - FIXED_ROWS;
            uint8[] bytes = "%d".printf(from_index).data;
            data.set(data.get_target(), 8, bytes);
        });

        if (!this.drag_dest_wired) {
            this.drag_dest_wired = true;
            // Not DestDefaults.ALL: its highlight would frame the whole
            // list, while a line shows where the mailbox will land
            Gtk.drag_dest_set(
                this.list,
                Gtk.DestDefaults.MOTION | Gtk.DestDefaults.DROP,
                DRAG_TARGETS,
                Gdk.DragAction.MOVE
            );
            this.list.drag_motion.connect(on_drag_motion);
            this.list.drag_leave.connect((context, time) => {
                clear_drop_line();
            });
            this.list.drag_data_received.connect(on_drag_data_received);
        }
    }

    // Row showing the drop line, and on which side of it
    private Gtk.ListBoxRow? drop_row = null;

    /**
     * Where a drop at the given height would put the mailbox: the
     * row to draw the line on, whether the line is above it, and the
     * resulting position among the smart mailboxes.
     */
    private bool find_drop(int y,
                           out Gtk.ListBoxRow? row,
                           out bool above,
                           out int position) {
        row = null;
        above = true;
        position = 0;
        int count = (int) load().length;
        if (count == 0) {
            return false;
        }
        Gtk.ListBoxRow? target = this.list.get_row_at_y(y);
        if (target == null) {
            // Below the last row
            row = this.list.get_row_at_index(count - 1 + FIXED_ROWS);
            above = false;
            position = count;
        } else if (target.get_index() < FIXED_ROWS) {
            // These stay first
            row = this.list.get_row_at_index(FIXED_ROWS);
            above = true;
            position = 0;
        } else {
            var alloc = Gtk.Allocation();
            target.get_allocation(out alloc);
            row = target;
            above = (y < alloc.y + alloc.height / 2);
            position = target.get_index() - FIXED_ROWS + (above ? 0 : 1);
        }
        return row != null;
    }

    private bool on_drag_motion(Gtk.Widget widget, Gdk.DragContext context,
                                int x, int y, uint time) {
        Gtk.ListBoxRow? row;
        bool above;
        int position;
        clear_drop_line();
        if (find_drop(y, out row, out above, out position)) {
            row.get_style_context().add_class(
                above ? "geary-drop-above" : "geary-drop-below"
            );
            this.drop_row = row;
        }
        Gdk.drag_status(context, Gdk.DragAction.MOVE, time);
        return true;
    }

    private void clear_drop_line() {
        if (this.drop_row != null) {
            this.drop_row.get_style_context().remove_class("geary-drop-above");
            this.drop_row.get_style_context().remove_class("geary-drop-below");
            this.drop_row = null;
        }
    }

    private void on_drag_data_received(Gtk.Widget widget,
                                       Gdk.DragContext context,
                                       int x, int y,
                                       Gtk.SelectionData data,
                                       uint info, uint time) {
        clear_drop_line();
        var text = new GLib.StringBuilder();
        foreach (uint8 c in data.get_data_with_length()) {
            text.append_c((char) c);
        }
        int from_index = int.parse(text.str);
        GLib.Variant[] items = load();
        Gtk.ListBoxRow? row = null;
        bool above = true;
        int position = 0;
        if (from_index < 0 || from_index >= items.length ||
            !find_drop(y, out row, out above, out position)) {
            Gtk.drag_finish(context, false, false, time);
            return;
        }

        // Removing the mailbox first shifts the ones after it
        if (position > from_index) {
            position--;
        }
        if (position != from_index) {
            var reordered = new Gee.ArrayList<GLib.Variant>();
            reordered.add_all_array(items);
            var moved = reordered.remove_at(from_index);
            reordered.insert(position.clamp(0, reordered.size), moved);
            save(reordered.to_array());
        }
        Gtk.drag_finish(context, true, false, time);
    }

    /** An icon telling what a smart mailbox looks for. */
    private string icon_for(string query) {
        string text = normalize_query(query).down();
        if ("is:starred" in text) {
            return "starred-symbolic";
        }
        if ("is:unread" in text) {
            return "mail-unread-symbolic";
        }
        if ("from:" in text) {
            return "avatar-default-symbolic";
        }
        return "folder-saved-search-symbolic";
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
