/*
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Displays the changes made in each version.
 *
 * They are read from CHANGELOG.md, which is built into the
 * application. Only the Markdown used by that file is supported.
 */
public class Dialogs.ChangelogDialog : Gtk.Dialog {


    private const string RESOURCE = "CHANGELOG.md";


    /** Converts inline Markdown (links, bold, code) to Pango markup. */
    internal static string to_markup(string text) {
        string markup = GLib.Markup.escape_text(text);
        try {
            markup = new GLib.Regex("\\[([^\\]]+)\\]\\((https?://[^)]+)\\)").replace(
                markup, -1, 0, "<a href=\"\\2\">\\1</a>"
            );
            // Other links are to files of the source code
            markup = new GLib.Regex("\\[([^\\]]+)\\]\\([^)]+\\)").replace(
                markup, -1, 0, "\\1"
            );
            markup = new GLib.Regex("\\*\\*([^*]+)\\*\\*").replace(
                markup, -1, 0, "<b>\\1</b>"
            );
            markup = new GLib.Regex("`([^`]+)`").replace(
                markup, -1, 0, "<tt>\\1</tt>"
            );
        } catch (GLib.RegexError err) {
            warning("Error formatting the changelog: %s", err.message);
        }
        return markup;
    }


    private Gtk.Box versions = new Gtk.Box(VERTICAL, 6);


    public ChangelogDialog(Gtk.Window? parent) {
        Object(
            transient_for: parent,
            modal: true,
            destroy_with_parent: true,
            use_header_bar: 1,
            // Translators: Title of the window listing the changes made
            // in each version
            title: _("What’s new"),
            default_width: 620,
            default_height: 560
        );

        this.versions.margin = 24;

        var scrolled = new Gtk.ScrolledWindow(null, null);
        scrolled.hscrollbar_policy = NEVER;
        scrolled.expand = true;
        scrolled.add(this.versions);

        var content = get_content_area();
        content.border_width = 0;
        content.add(scrolled);

        try {
            load((string) GLib.resources_lookup_data(
                Application.Client.RESOURCE_BASE_PATH + "/" + RESOURCE, NONE
            ).get_data());
        } catch (GLib.Error err) {
            warning("Error loading the changelog: %s", err.message);
        }
        content.show_all();
        // Otherwise the first link gets it, and is scrolled to
        scrolled.can_focus = true;
        scrolled.grab_focus();
    }

    private void load(string changelog) {
        // What comes before the first version is about the file itself
        bool started = false;
        foreach (unowned string line in changelog.split("\n")) {
            if (line.has_prefix("## ")) {
                started = true;
                add_text(line.substring(3), "geary-changelog-version");
            } else if (!started) {
                continue;
            } else if (line.has_prefix("### ")) {
                add_text(line.substring(4), "geary-changelog-kind");
            } else if (line.has_prefix("# ")) {
                add_text(line.substring(2), "geary-changelog-part");
            } else if (line.has_prefix("- ")) {
                add_change(line.substring(2));
            } else if (line != "---" &&
                       !line.has_prefix("Commits ") &&
                       !Geary.String.is_empty_or_whitespace(line)) {
                add_text(line, null);
            }
        }
    }

    private void add_change(string text) {
        var bullet = new Gtk.Label("•");
        bullet.valign = START;
        var row = new Gtk.Box(HORIZONTAL, 8);
        row.margin_start = 6;
        row.add(bullet);
        row.add(new_label(text));
        this.versions.add(row);
    }

    private void add_text(string text, string? style_class) {
        var label = new_label(text);
        if (style_class != null) {
            label.get_style_context().add_class(style_class);
        }
        this.versions.add(label);
    }

    private Gtk.Label new_label(string text) {
        var label = new Gtk.Label(null);
        label.set_markup(to_markup(text));
        label.halign = START;
        label.xalign = 0;
        label.wrap = true;
        label.wrap_mode = WORD_CHAR;
        return label;
    }

}
