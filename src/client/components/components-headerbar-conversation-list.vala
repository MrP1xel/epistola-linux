/*
 * Copyright © 2017 Software Freedom Conservancy Inc.
 * Copyright © 2021 Michael Gratton <mike@vee.net>
 * Copyright © 2022 Cédric Bellegarde <cedric.bellegarde@adishatz.org>
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */


/**
 * The conversation list headerbar.
 *
 * @see Application.MainWindow
 */
[GtkTemplate (ui = "/org/gnome/Geary/components-headerbar-conversation-list.ui")]
public class Components.ConversationListHeaderBar : Hdy.HeaderBar {

    public string account { get; set; }
    public string folder { get; set; }
    public bool search_open { get; set; default = false; }
    public bool selection_open { get; set; default = false; }

    [GtkChild] private unowned Gtk.ToggleButton search_button;
    [GtkChild] private unowned Gtk.ToggleButton selection_button;
    [GtkChild] public unowned Gtk.Button back_button;

    /**
     * Local patch (geary-customized): emitted when the list filter
     * changes. The value is a ConversationList.View.FilterMode.
     */
    public signal void filter_changed(ConversationList.View.FilterMode mode);

    private Gtk.MenuButton filter_button;


    construct {
        this.bind_property("account", this, "title", BindingFlags.SYNC_CREATE);
        this.bind_property("folder", this, "subtitle", BindingFlags.SYNC_CREATE);

        this.bind_property(
            "search-open",
            this.search_button, "active",
            SYNC_CREATE | BIDIRECTIONAL
        );
        this.bind_property(
            "selection-open",
            this.selection_button, "active",
            SYNC_CREATE | BIDIRECTIONAL
        );

        add_filter_button();
    }

    private void add_filter_button() {
        this.filter_button = new Gtk.MenuButton();
        this.filter_button.image = new Gtk.Image.from_icon_name(
            "geary-funnel-symbolic", Gtk.IconSize.BUTTON
        );
        // Translators: Tooltip of the conversation list filter button
        this.filter_button.tooltip_text = _("Filter conversations");
        this.filter_button.valign = Gtk.Align.CENTER;

        var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 2);
        box.margin = 6;
        Gtk.RadioButton? group = null;
        string[] labels = {
            // Translators: Conversation list filter
            _("All conversations"),
            // Translators: Conversation list filter
            _("Unread"),
            // Translators: Conversation list filter
            _("Starred"),
            // Translators: Conversation list filter
            _("Important"),
        };
        ConversationList.View.FilterMode[] modes = {
            ConversationList.View.FilterMode.ALL,
            ConversationList.View.FilterMode.UNREAD,
            ConversationList.View.FilterMode.STARRED,
            ConversationList.View.FilterMode.IMPORTANT,
        };
        for (int i = 0; i < labels.length; i++) {
            var radio = new Gtk.RadioButton.with_label_from_widget(
                group, labels[i]
            );
            if (group == null) {
                group = radio;
            }
            var mode = modes[i];
            radio.toggled.connect(() => {
                if (radio.active) {
                    on_filter_selected(mode);
                }
            });
            box.pack_start(radio, false, false, 0);
        }
        box.show_all();

        var popover = new Gtk.Popover(this.filter_button);
        popover.add(box);
        this.filter_button.popover = popover;
        this.filter_button.show_all();
        this.pack_end(this.filter_button);
    }

    private void on_filter_selected(ConversationList.View.FilterMode mode) {
        var style = this.filter_button.get_style_context();
        if (mode == ConversationList.View.FilterMode.ALL) {
            style.remove_class("suggested-action");
        } else {
            style.add_class("suggested-action");
        }
        this.filter_button.popover.popdown();
        filter_changed(mode);
    }
}
