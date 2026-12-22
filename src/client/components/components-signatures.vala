/*
 * Copyright 2026 geary-customized contributors
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Local patch (geary-customized): named email signatures.
 *
 * Signatures are stored in the `signatures` GSettings key. One of them
 * can be common to every address (`signature-common`), and an address
 * can have its own choice instead (`signature-by-address`).
 */
public class Components.Signatures : GLib.Object {

    /** Identifier standing for "no signature". */
    public const string NONE = "";

    private const string LIST_KEY = "signatures";
    private const string COMMON_KEY = "signature-common";
    private const string BY_ADDRESS_KEY = "signature-by-address";

    /** A signature and its name. */
    public class Signature : GLib.Object {
        public string id { get; construct set; }
        public string name { get; set; }
        public string html { get; set; }

        public Signature(string id, string name, string html) {
            Object(id: id, name: name, html: html);
        }
    }

    private static Signatures? instance = null;

    /** Returns the shared instance. */
    public static Signatures get_default() {
        if (Signatures.instance == null) {
            Signatures.instance = new Signatures();
        }
        return Signatures.instance;
    }

    /** Emitted when a signature is added, changed or removed. */
    public signal void changed();

    /** The signature of addresses without a choice of their own. */
    public string common {
        owned get {
            string id = this.settings.get_string(COMMON_KEY);
            return (get(id) != null) ? id : NONE;
        }
        set { this.settings.set_string(COMMON_KEY, value); }
    }

    private GLib.Settings settings;


    private Signatures() {
        this.settings = new GLib.Settings(Application.Client.SCHEMA_ID);
        this.settings.changed[LIST_KEY].connect(() => { changed(); });
    }

    /** All signatures, in the order they were added. */
    public Gee.List<Signature> list() {
        var all = new Gee.ArrayList<Signature>();
        var iter = this.settings.get_value(LIST_KEY).iterator();
        string id, name, html;
        while (iter.next("(sss)", out id, out name, out html)) {
            all.add(new Signature(id, name, html));
        }
        return all;
    }

    /** Returns a signature, or null if there is none with this id. */
    public new Signature? get(string id) {
        foreach (var signature in list()) {
            if (signature.id == id) {
                return signature;
            }
        }
        return null;
    }

    /** Adds a signature. The first one becomes the common one. */
    public void add(string name, string html) {
        var all = list();
        var added = new Signature(GLib.Uuid.string_random(), name, html);
        all.add(added);
        if (all.size == 1) {
            this.common = added.id;
        }
        save(all);
    }

    /** Replaces the name and content of a signature. */
    public void update(string id, string name, string html) {
        var all = list();
        foreach (var signature in all) {
            if (signature.id == id) {
                signature.name = name;
                signature.html = html;
            }
        }
        save(all);
    }

    /** Removes a signature, wherever it is used. */
    public void remove(string id) {
        if (this.settings.get_string(COMMON_KEY) == id) {
            this.common = NONE;
        }
        var choices = load_choices();
        foreach (string address in choices.keys.to_array()) {
            if (choices.get(address) == id) {
                choices.unset(address);
            }
        }
        save_choices(choices);

        var all = list();
        var kept = new Gee.ArrayList<Signature>();
        foreach (var signature in all) {
            if (signature.id != id) {
                kept.add(signature);
            }
        }
        save(kept);
    }

    /**
     * The choice made for an address: a signature, {@link NONE}, or
     * null when it has none and uses the common signature.
     */
    public string? get_choice(string address) {
        string? id = load_choices().get(address.down());
        return (id == null || id == NONE || get(id) != null) ? id : null;
    }

    /** Sets the choice of an address, or removes it when null. */
    public void set_choice(string address, string? id) {
        var choices = load_choices();
        if (id != null) {
            choices.set(address.down(), id);
        } else {
            choices.unset(address.down());
        }
        save_choices(choices);
    }

    private void save(Gee.List<Signature> all) {
        var builder = new GLib.VariantBuilder(new GLib.VariantType("a(sss)"));
        foreach (var signature in all) {
            builder.add("(sss)", signature.id, signature.name, signature.html);
        }
        this.settings.set_value(LIST_KEY, builder.end());
    }

    private Gee.Map<string,string> load_choices() {
        var choices = new Gee.HashMap<string,string>();
        var iter = this.settings.get_value(BY_ADDRESS_KEY).iterator();
        string address, id;
        while (iter.next("{ss}", out address, out id)) {
            choices.set(address, id);
        }
        return choices;
    }

    private void save_choices(Gee.Map<string,string> choices) {
        var builder = new GLib.VariantBuilder(new GLib.VariantType("a{ss}"));
        foreach (var choice in choices.entries) {
            builder.add("{ss}", choice.key, choice.value);
        }
        this.settings.set_value(BY_ADDRESS_KEY, builder.end());
    }
}


/** Dialog creating or editing a signature. */
public class Components.SignatureDialog : Gtk.Dialog {

    private string? id;
    private Gtk.Entry name_entry = new Gtk.Entry();
    private Accounts.SignatureWebView view;

    public SignatureDialog(Gtk.Window parent,
                           Application.Configuration config,
                           Signatures.Signature? signature) {
        Object(
            use_header_bar: 1,
            modal: true,
            destroy_with_parent: true,
            transient_for: parent,
            default_width: 560,
            default_height: 380
        );
        this.id = (signature != null) ? signature.id : null;
        // Translators: Title of the dialog creating a signature
        this.title = (signature == null) ? _("New signature")
            // Translators: Title of the dialog changing a signature
            : _("Edit signature");
        add_button(_("_Cancel"), Gtk.ResponseType.CANCEL);
        var save = add_button(_("_Save"), Gtk.ResponseType.OK);
        save.get_style_context().add_class("suggested-action");
        set_default_response(Gtk.ResponseType.OK);

        // Translators: Label of a signature's name
        var name_label = new Gtk.Label.with_mnemonic(_("_Name"));
        name_label.mnemonic_widget = this.name_entry;
        // Translators: Placeholder of a signature's name
        this.name_entry.placeholder_text = _("For example Work");
        this.name_entry.hexpand = true;
        this.name_entry.activates_default = true;
        this.name_entry.changed.connect(() => {
            save.sensitive = this.name_entry.text.strip() != "";
        });
        save.sensitive = false;

        var name_box = new Gtk.Box(HORIZONTAL, 12);
        name_box.add(name_label);
        name_box.add(this.name_entry);

        this.view = new Accounts.SignatureWebView(config);
        this.view.expand = true;
        this.view.content_loaded.connect(() => {
            // Not before: it can crash the web process
            this.view.set_editable.begin(true, null);
        });

        var tools = new Gtk.Box(HORIZONTAL, 0);
        tools.get_style_context().add_class("linked");
        tools.add(new_tool("format-text-bold-symbolic", _("Bold"), "Bold"));
        tools.add(new_tool("format-text-italic-symbolic", _("Italic"), "Italic"));
        tools.add(new_tool("format-text-underline-symbolic", _("Underline"), "Underline"));

        var color = new Gtk.ColorButton();
        color.focus_on_click = false;
        // Translators: Tooltip in the signature dialog
        color.tooltip_text = _("Text colour");
        color.color_set.connect(() => {
            var rgba = color.rgba;
            this.view.execute_editing_command_with_argument(
                "ForeColor", "#%02x%02x%02x".printf(
                    (uint) (rgba.red * 255 + 0.5),
                    (uint) (rgba.green * 255 + 0.5),
                    (uint) (rgba.blue * 255 + 0.5)
                )
            );
        });

        var toolbar = new Gtk.Box(HORIZONTAL, 6);
        toolbar.add(tools);
        toolbar.add(color);
        toolbar.add(new_link_button());

        var frame = new Gtk.Frame(null);
        frame.add(this.view);

        var content = get_content_area();
        content.margin = 12;
        content.spacing = 12;
        content.add(name_box);
        content.add(toolbar);
        content.add(frame);
        content.show_all();

        if (signature != null) {
            this.name_entry.text = signature.name;
        }
        this.view.load_html(
            (signature != null) ? Geary.HTML.smart_escape(signature.html) : ""
        );
        this.response.connect((response) => {
            if (response == Gtk.ResponseType.OK) {
                save_and_close.begin();
            } else {
                destroy();
            }
        });
    }

    private Gtk.Button new_tool(string icon, string tooltip, string command) {
        var button = new Gtk.Button.from_icon_name(icon, Gtk.IconSize.BUTTON);
        // Keep the focus, and so the selection, in the signature
        button.focus_on_click = false;
        button.tooltip_text = tooltip;
        button.clicked.connect(() => {
            this.view.execute_editing_command(command);
        });
        return button;
    }

    private Gtk.MenuButton new_link_button() {
        var entry = new Gtk.Entry();
        entry.placeholder_text = "https://";
        entry.width_chars = 28;
        // Translators: Button adding a link to a signature
        var insert = new Gtk.Button.with_label(_("Insert"));
        var box = new Gtk.Box(HORIZONTAL, 6);
        box.margin = 6;
        box.add(entry);
        box.add(insert);
        box.show_all();

        var button = new Gtk.MenuButton();
        button.add(new Gtk.Image.from_icon_name(
            "insert-link-symbolic", Gtk.IconSize.BUTTON
        ));
        button.focus_on_click = false;
        // Translators: Tooltip in the signature dialog
        button.tooltip_text = _("Add a link");
        var popover = new Gtk.Popover(button);
        popover.add(box);
        button.popover = popover;

        insert.clicked.connect(() => {
            string url = entry.text.strip();
            popover.popdown();
            if (url == "") {
                return;
            }
            string label = url;
            if (!url.contains(":")) {
                url = (url.contains("@") ? "mailto:" : "https://") + url;
            }
            if (this.view.has_selection) {
                this.view.execute_editing_command_with_argument(
                    "CreateLink", url
                );
            } else {
                this.view.execute_editing_command_with_argument(
                    "InsertHTML", "<a href=\"%s\">%s</a>".printf(
                        GLib.Markup.escape_text(url),
                        GLib.Markup.escape_text(label)
                    )
                );
            }
            entry.text = "";
        });
        entry.activate.connect(() => { insert.clicked(); });
        return button;
    }

    private async void save_and_close() {
        string name = this.name_entry.text.strip();
        if (name == "") {
            return;
        }
        try {
            string html = (yield this.view.get_html()) ?? "";
            if (this.id != null) {
                Signatures.get_default().update(this.id, name, html);
            } else {
                Signatures.get_default().add(name, html);
            }
            destroy();
        } catch (GLib.Error err) {
            warning("Could not read the signature: %s", err.message);
        }
    }
}


/** Preferences page listing the signatures and where they are used. */
public class Components.SignaturesPage : Hdy.PreferencesPage {

    // Combo box ids, which can't be a signature's
    private const string ID_COMMON = "=common";
    private const string ID_NONE = "=none";

    private weak Application.Client application;
    private Hdy.PreferencesGroup list_group = new Hdy.PreferencesGroup();
    private Hdy.PreferencesGroup use_group = new Hdy.PreferencesGroup();
    private Gee.List<Gtk.Widget> rows = new Gee.ArrayList<Gtk.Widget>();
    private ulong changed_handler;

    public SignaturesPage(Application.Client application) {
        this.application = application;
        // Translators: Preferences page title
        this.title = _("Signatures");
        this.icon_name = "document-edit-symbolic";

        // Translators: Preferences group title
        this.list_group.title = _("Your signatures");
        // Translators: Preferences group title
        this.use_group.title = _("Automatic signature");
        // Translators: Preferences group description
        this.use_group.description = _(
            "Added to new emails. It can be replaced while writing, with the Signature button."
        );
        add(this.list_group);
        add(this.use_group);
        rebuild();
        show_all();

        var signatures = Signatures.get_default();
        this.changed_handler = signatures.changed.connect(rebuild);
        this.destroy.connect(() => {
            if (this.changed_handler != 0) {
                signatures.disconnect(this.changed_handler);
                this.changed_handler = 0;
            }
        });
    }

    private void rebuild() {
        foreach (var row in this.rows) {
            row.destroy();
        }
        this.rows.clear();

        var signatures = Signatures.get_default();
        var all = signatures.list();
        foreach (var signature in all) {
            add_row(this.list_group, new_signature_row(signature));
        }

        var add_new = new Gtk.Button.from_icon_name(
            "list-add-symbolic", Gtk.IconSize.BUTTON
        );
        add_new.valign = CENTER;
        add_new.clicked.connect(() => { edit(null); });
        var add_new_row = new Hdy.ActionRow();
        // Translators: Preferences row adding a signature
        add_new_row.title = _("Add a signature");
        add_new_row.activatable_widget = add_new;
        add_new_row.add(add_new);
        add_row(this.list_group, add_new_row);

        // Common signature
        var common = new_combo(all);
        common.active_id = (signatures.common != Signatures.NONE)
            ? signatures.common : ID_NONE;
        common.changed.connect(() => {
            string id = common.active_id ?? ID_NONE;
            signatures.common = (id == ID_NONE) ? Signatures.NONE : id;
        });
        var common_row = new Hdy.ActionRow();
        // Translators: Preferences row, signature used by every address
        common_row.title = _("All addresses");
        common_row.activatable_widget = common;
        common_row.add(common);
        add_row(this.use_group, common_row);

        // One row for each address
        try {
            foreach (var account in this.application.engine.get_accounts()) {
                foreach (var mailbox in account.information.sender_mailboxes) {
                    add_row(
                        this.use_group,
                        new_address_row(account.information, mailbox.address, all)
                    );
                }
            }
        } catch (GLib.Error err) {
            debug("Could not list accounts: %s", err.message);
        }
    }

    private void add_row(Hdy.PreferencesGroup group, Gtk.Widget row) {
        row.show_all();
        group.add(row);
        this.rows.add(row);
    }

    private Gtk.Widget new_signature_row(Signatures.Signature signature) {
        var row = new Hdy.ActionRow();
        row.title = signature.name;
        row.subtitle = Geary.String.reduce_whitespace(
            Geary.HTML.html_to_text(signature.html, false)
        );
        row.subtitle_lines = 1;

        var change = new Gtk.Button.from_icon_name(
            "document-edit-symbolic", Gtk.IconSize.BUTTON
        );
        change.valign = CENTER;
        // Translators: Tooltip of the button changing a signature
        change.tooltip_text = _("Edit this signature");
        change.clicked.connect(() => { edit(signature); });
        row.activatable_widget = change;

        var remove = new Gtk.Button.from_icon_name(
            "user-trash-symbolic", Gtk.IconSize.BUTTON
        );
        remove.valign = CENTER;
        // Translators: Tooltip of the button removing a signature
        remove.tooltip_text = _("Remove this signature");
        remove.clicked.connect(() => { confirm_remove(signature); });

        row.add(change);
        row.add(remove);
        return row;
    }

    private Gtk.Widget new_address_row(Geary.AccountInformation account,
                                       string address,
                                       Gee.List<Signatures.Signature> all) {
        var signatures = Signatures.get_default();
        var combo = new_combo(all);
        combo.prepend(
            ID_COMMON,
            has_account_signature(account)
                // Translators: Signature choice, the one of the account's settings
                ? _("Account's signature")
                // Translators: Signature choice, same as for all addresses
                : _("Same as all addresses")
        );
        string? choice = signatures.get_choice(address);
        combo.active_id = (choice == null) ? ID_COMMON
            : (choice == Signatures.NONE) ? ID_NONE : choice;
        combo.changed.connect(() => {
            string id = combo.active_id ?? ID_COMMON;
            signatures.set_choice(
                address,
                (id == ID_COMMON) ? null
                    : (id == ID_NONE) ? Signatures.NONE : id
            );
        });

        var row = new Hdy.ActionRow();
        row.title = address;
        row.activatable_widget = combo;
        row.add(combo);
        return row;
    }

    /** Whether the account has Geary's original, own signature. */
    internal static bool has_account_signature(Geary.AccountInformation account) {
        return account.use_signature;
    }

    private Gtk.ComboBoxText new_combo(Gee.List<Signatures.Signature> all) {
        var combo = new Gtk.ComboBoxText();
        combo.valign = CENTER;
        // Translators: Signature choice, no signature
        combo.append(ID_NONE, _("No signature"));
        foreach (var signature in all) {
            combo.append(signature.id, signature.name);
        }
        return combo;
    }

    private void edit(Signatures.Signature? signature) {
        var window = get_toplevel() as Gtk.Window;
        if (window != null) {
            new SignatureDialog(
                window, this.application.config, signature
            ).present();
        }
    }

    private void confirm_remove(Signatures.Signature signature) {
        var dialog = new Gtk.MessageDialog(
            get_toplevel() as Gtk.Window,
            MODAL | DESTROY_WITH_PARENT,
            WARNING, NONE,
            // Translators: Question before removing a signature
            _("Remove the signature “%s”?"), signature.name
        );
        dialog.add_button(_("_Cancel"), Gtk.ResponseType.CANCEL);
        var button = dialog.add_button(_("_Remove"), Gtk.ResponseType.OK);
        button.get_style_context().add_class("destructive-action");
        dialog.response.connect((response) => {
            dialog.destroy();
            if (response == Gtk.ResponseType.OK) {
                Signatures.get_default().remove(signature.id);
            }
        });
        dialog.present();
    }
}
