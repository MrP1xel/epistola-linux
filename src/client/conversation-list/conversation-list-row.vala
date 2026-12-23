/*
 * Copyright © 2022 John Renner <john@jrenner.net>
 * Copyright © 2022 Cédric Bellegarde <cedric.bellegarde@adishatz.org>
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */


/**
 * A conversation list row displaying an email summary
 */
[GtkTemplate (ui = "/org/gnome/Geary/conversation-list-row.ui")]
internal class ConversationList.Row : Gtk.ListBoxRow {

    private Gee.List<Geary.RFC822.MailboxAddress>? user_accounts  {
        owned get {
            return conversation.base_folder.account.information.sender_mailboxes;
        }
    }

    [GtkChild] unowned Gtk.Label preview;
    [GtkChild] unowned Gtk.Box preview_row;
    [GtkChild] unowned Gtk.Label subject;
    [GtkChild] unowned Gtk.Label participants;
    [GtkChild] unowned Gtk.Label date;
    [GtkChild] unowned Gtk.Label count_badge;

    [GtkChild] unowned Gtk.Image read_icon;
    [GtkChild] unowned Gtk.Image flagged_icon;
    [GtkChild] unowned Gtk.Box buttons;

    // State of the parcel the conversation is about, in place of the
    // preview: for these emails, it would only be links
    private Parcels.Store? parcels;
    private Parcels.Pill? parcel_pill = null;

    /** Whether previews are enabled in the preferences. */
    public bool show_preview { get; set; default = true; }

    // Local patch (geary-customized): "Important" tag
    private Gtk.Button important_button;

    [GtkChild] unowned Gtk.Box container;
    [GtkChild (name = "Header")] unowned Gtk.Box header_box;
    [GtkChild] unowned Gtk.Stack stack;
    [GtkChild] unowned Gtk.CheckButton selected_button;

    internal Geary.App.Conversation conversation;
    private Application.Configuration config;
    private DateTime? recv_time;

    internal signal void toggle_flag(ConversationList.Row row,
                                     Geary.NamedFlag flag);
    internal signal void toggle_selection(ConversationList.Row row,
                                          bool active);

    // Local patch (geary-customized): archive/trash buttons on hover
    internal signal void move_requested(ConversationList.Row row,
                                        Geary.Folder.SpecialUse destination);

    internal Row(Application.Configuration config,
                 Geary.App.Conversation conversation,
                 bool selection_mode_enabled,
                 Parcels.Store? parcels = null) {
        this.config = config;
        this.conversation = conversation;
        this.parcels = parcels;

        conversation.email_flags_changed.connect(update_flags);

        config.bind(Application.Configuration.DISPLAY_PREVIEW_KEY,
                    this, "show-preview", GLib.SettingsBindFlags.GET);
        this.notify["show-preview"].connect(update_parcel);

        if (selection_mode_enabled) {
            set_selection_enabled(true);
        }

        add_hover_actions();
        add_important_button();
        update();
    }

    /**
     * Local patch (geary-customized): shows which account the
     * conversation belongs to, as a coloured bar on the left of the
     * row and a label with the account's name before the sender.
     */
    internal void show_account() {
        Geary.AccountInformation account =
            this.conversation.base_folder.account.information;
        string color = Components.AccountColors.get_color(account);

        var bar = new Gtk.Box(Gtk.Orientation.VERTICAL, 0);
        bar.width_request = 4;
        bar.get_style_context().add_class("geary-account-bar");
        Components.AccountColors.paint(bar, "background-color: %s;".printf(color));
        this.container.pack_start(bar, false, false, 0);
        this.container.reorder_child(bar, 0);
        bar.show();

        var label = new Gtk.Label(account.display_name);
        label.ellipsize = Pango.EllipsizeMode.END;
        label.max_width_chars = 14;
        label.valign = Gtk.Align.CENTER;
        label.tooltip_text = account.primary_mailbox.address;
        label.get_style_context().add_class("geary-account-badge");
        Components.AccountColors.paint(
            label, "background-color: %s; color: #ffffff;".printf(color)
        );
        this.header_box.pack_start(label, false, false, 0);
        this.header_box.reorder_child(label, 0);
        label.show();
    }

    private Gtk.Button new_hover_button(string icon_name, string tooltip) {
        var button = new Gtk.Button.from_icon_name(
            icon_name, Gtk.IconSize.BUTTON
        );
        button.can_focus = false;
        button.relief = Gtk.ReliefStyle.NONE;
        button.valign = Gtk.Align.CENTER;
        button.tooltip_text = tooltip;
        button.get_style_context().add_class("conversation-ephemeral-button");
        button.show();
        return button;
    }

    private void add_important_button() {
        this.important_button = new_hover_button(
            "mail-mark-important-symbolic",
            // Translators: Tooltip for a button in the conversation list
            _("Mark as important")
        );
        this.important_button.get_style_context().add_class("important-button");
        this.important_button.clicked.connect(() => {
            toggle_flag(this, Geary.EmailFlags.IMPORTANT);
        });
        this.buttons.pack_start(this.important_button, false, true, 0);
    }

    private void add_hover_actions() {
        var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 0);
        box.homogeneous = true;
        box.valign = Gtk.Align.CENTER;

        Geary.Folder folder = this.conversation.base_folder;
        if (folder is Geary.FolderSupport.Archive) {
            // Translators: Tooltip for a button in the conversation list
            var archive = new_hover_button("mail-archive-symbolic", _("Archive conversation"));
            archive.clicked.connect(() => { move_requested(this, ARCHIVE); });
            box.pack_start(archive, false, true, 0);
        }
        if (Application.Controller.does_folder_support_trash(folder)) {
            // Translators: Tooltip for a button in the conversation list
            var trash = new_hover_button("user-trash-symbolic", _("Move to Trash"));
            trash.clicked.connect(() => { move_requested(this, TRASH); });
            box.pack_start(trash, false, true, 0);
        }

        if (box.get_children().length() > 0) {
            box.show();
            this.container.pack_end(box, false, false, 0);
        }
    }

    internal void update() {
        Geary.Email? last_email = conversation.get_latest_recv_email(
            Geary.App.Conversation.Location.ANYWHERE
        );

        if (last_email != null) {
            var text = Util.Email.strip_subject_prefixes(last_email);
            this.subject.set_text(text);
            this.preview.set_text(last_email.get_preview_as_string());
            this.recv_time = last_email.properties.date_received.to_local();
            refresh_time();
        }

        this.participants.set_markup(get_participants());

        var count = conversation.get_count();
        if (count > 1) {
            this.count_badge.set_text(conversation.get_count().to_string());
        } else {
            this.count_badge.hide();
        }

        update_parcel();
        update_flags(null);

    }

    /** Shows the state of the parcel, if any, or else the preview. */
    internal void update_parcel() {
        Parcels.Parcel? parcel = (this.parcels != null)
            ? this.parcels.get_for_conversation(this.conversation) : null;
        if (parcel != null) {
            if (this.parcel_pill == null) {
                this.parcel_pill = new Parcels.Pill();
                this.preview_row.pack_start(this.parcel_pill, true, true, 0);
                this.preview_row.reorder_child(this.parcel_pill, 0);
            }
            this.parcel_pill.update(parcel, new GLib.DateTime.now_local());
        } else if (this.parcel_pill != null) {
            this.parcel_pill.destroy();
            this.parcel_pill = null;
        }
        this.preview.visible = (parcel == null);
        this.preview_row.visible = (parcel != null || this.show_preview);
    }

    internal void set_selection_enabled(bool enabled) {
        if (enabled) {
            this.selected_button.show();
            set_button_active(this.is_selected());
            this.state_flags_changed.connect(update_button);
            this.selected_button.toggled.connect(update_state_flags);
            this.stack.set_visible_child_name("selection-button");
        } else {
            this.stack.set_visible_child_name("buttons");
            this.state_flags_changed.disconnect(update_button);
            this.selected_button.toggled.disconnect(update_state_flags);
            set_button_active(false);
            this.selected_button.hide();
        }
    }

    internal void refresh_time() {
        if (this.recv_time != null) {
            // conversation list store sorts by date-received, so display that
            // instead of the sent time
            this.date.set_text(Util.Date.pretty_print(
                this.recv_time,
                this.config.clock_format
            ));
        }
    }

    private void set_button_active(bool active) {
        this.selected_button.set_active(active);
        if (active) {
            this.get_style_context().add_class("selected");
            this.set_state_flags(Gtk.StateFlags.SELECTED, false);
        } else {
            this.get_style_context().remove_class("selected");
            this.unset_state_flags(Gtk.StateFlags.SELECTED);
        }
    }
    private void update_button() {
        bool is_selected = (Gtk.StateFlags.SELECTED in this.get_state_flags());

        this.selected_button.toggled.disconnect(update_state_flags);
        set_button_active(is_selected);
        this.selected_button.toggled.connect(update_state_flags);

    }

    private void update_state_flags() {
        this.state_flags_changed.disconnect(update_button);
        toggle_selection(this, this.selected_button.get_active());
        this.state_flags_changed.connect(update_button);
    }

    private void update_flags(Geary.Email? email) {
        // Local patch (geary-customized): a small filled dot for
        // unread, like Apple Mail, instead of an envelope icon
        if (conversation.is_unread()) {
            get_style_context().add_class("unread");
            read_icon.set_from_icon_name("media-record-symbolic", Gtk.IconSize.BUTTON);
            read_icon.set_pixel_size(10);
            read_icon.tooltip_text = _("Mark as read");
        } else {
            get_style_context().remove_class("unread");
            read_icon.set_from_icon_name("mail-read-symbolic", Gtk.IconSize.BUTTON);
            read_icon.tooltip_text = _("Mark as unread");
        }

        if (conversation.is_important()) {
            get_style_context().add_class("important");
            // Translators: Tooltip for a button in the conversation list
            this.important_button.tooltip_text = _("Remove the Important tag");
        } else {
            get_style_context().remove_class("important");
            this.important_button.tooltip_text = _("Mark as important");
        }

        // Re-run the list's filter for this row
        this.changed();

        if (conversation.is_flagged()) {
            get_style_context().add_class("starred");
            flagged_icon.set_from_icon_name("starred-symbolic", Gtk.IconSize.BUTTON);
        } else {
            get_style_context().remove_class("starred");
            flagged_icon.set_from_icon_name("non-starred-symbolic", Gtk.IconSize.BUTTON);
        }
    }

    [GtkCallback] private void on_unread_button_clicked() {
        toggle_flag(this, Geary.EmailFlags.UNREAD);
    }

    [GtkCallback] private void on_flagged_button_clicked() {
        toggle_flag(this, Geary.EmailFlags.FLAGGED);
    }

    private string get_participants() {
        var participants = new Gee.ArrayList<Participant>();
        Gee.List<Geary.Email> emails = conversation.get_emails(
                          Geary.App.Conversation.Ordering.RECV_DATE_ASCENDING);

        foreach (Geary.Email message in emails) {
            Geary.RFC822.MailboxAddresses? addresses =
                conversation.base_folder.used_as.is_outgoing()
                ? new Geary.RFC822.MailboxAddresses.single(Util.Email.get_primary_originator(message))
                : message.from;

            if (addresses == null) {
                continue;
            }

            foreach (Geary.RFC822.MailboxAddress address in addresses) {
                Participant participant_display = new Participant(address);
                int existing_index = participants.index_of(participant_display);
                if (existing_index < 0) {
                    participants.add(participant_display);
                    continue;
                }
            }
        }

        if (participants.size == 0) {
            return "";
        }

        if(participants.size == 1) {
            return participants[0].get_full_markup(this.user_accounts);
        }

        StringBuilder builder = new StringBuilder();
        bool first = true;
        foreach (Participant participant in participants) {
            if (!first) {
                builder.append(", ");
            }

            builder.append(participant.get_short_markup(this.user_accounts));
            first = false;
        }

        return builder.str;
    }
}
