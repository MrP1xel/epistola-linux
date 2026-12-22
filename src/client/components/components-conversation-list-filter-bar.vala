/*
 * Copyright 2026 geary-customized contributors
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Local patch (geary-customized): a row of icons above the
 * conversation list, to show all conversations, or only the unread,
 * starred or important ones.
 */
public class Components.ConversationListFilterBar : Gtk.Box {

    /** Emitted when another filter is chosen. */
    public signal void filter_changed(ConversationList.View.FilterMode mode);


    public ConversationListFilterBar() {
        Object(orientation: Gtk.Orientation.HORIZONTAL, spacing: 0);
        this.halign = Gtk.Align.CENTER;
        this.margin_top = 6;
        this.margin_bottom = 6;
        get_style_context().add_class("linked");
        get_style_context().add_class("geary-filter-bar");

        Gtk.RadioButton? group = null;
        group = add_filter(
            group, "view-list-symbolic",
            // Translators: Tooltip of a conversation list filter
            _("All conversations"),
            ConversationList.View.FilterMode.ALL, null
        );
        add_filter(
            group, "mail-unread-symbolic",
            // Translators: Tooltip of a conversation list filter
            _("Unread conversations"),
            ConversationList.View.FilterMode.UNREAD, null
        );
        add_filter(
            group, "starred-symbolic",
            // Translators: Tooltip of a conversation list filter
            _("Starred conversations"),
            ConversationList.View.FilterMode.STARRED, "geary-filter-starred"
        );
        add_filter(
            group, "mail-mark-important-symbolic",
            // Translators: Tooltip of a conversation list filter
            _("Important conversations"),
            ConversationList.View.FilterMode.IMPORTANT, "geary-filter-important"
        );
        show_all();
    }

    private Gtk.RadioButton add_filter(Gtk.RadioButton? group,
                                       string icon_name,
                                       string tooltip,
                                       ConversationList.View.FilterMode mode,
                                       string? style_class) {
        var button = new Gtk.RadioButton.from_widget(group);
        button.set_mode(false);
        button.can_focus = false;
        button.tooltip_text = tooltip;
        button.image = new Gtk.Image.from_icon_name(
            icon_name, Gtk.IconSize.BUTTON
        );
        button.always_show_image = true;
        if (style_class != null) {
            button.get_style_context().add_class(style_class);
        }
        button.toggled.connect(() => {
            if (button.active) {
                filter_changed(mode);
            }
        });
        pack_start(button, false, false, 0);
        return button;
    }
}
