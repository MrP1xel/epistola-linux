/*
 * Copyright 2026 geary-customized contributors
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Local patch (geary-customized): a colour for each account, used to
 * tell accounts apart in the unified mailbox.
 *
 * Accounts get colours in the order they were added, so the same
 * account keeps the same colour.
 */
namespace Components.AccountColors {

    private const string[] PALETTE = {
        "#1c71d8", // blue
        "#e66100", // orange
        "#26a269", // green
        "#9141ac", // purple
        "#c01c28", // red
        "#986a44", // brown
        "#0e7c86", // teal
        "#c64600"  // dark orange
    };

    public string get_color(Geary.AccountInformation account) {
        int index = account.ordinal;
        if (index < 0) {
            index = -index;
        }
        return PALETTE[index % PALETTE.length];
    }

    /** Applies a CSS declaration block to a single widget. */
    public void paint(Gtk.Widget widget, string declarations) {
        var provider = new Gtk.CssProvider();
        try {
            provider.load_from_data("* { %s }".printf(declarations));
            widget.get_style_context().add_provider(
                provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            );
        } catch (GLib.Error err) {
            debug("Account colour CSS: %s", err.message);
        }
    }
}
