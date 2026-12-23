/*
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later).  See the COPYING file in this distribution.
 */

/** Bars showing how far a parcel has got, in the conversation list. */
public class Parcels.Pill : Gtk.Box {


    private Gtk.Label label = new Gtk.Label(null);
    private Gtk.Box steps = new Gtk.Box(HORIZONTAL, 2);


    public Pill() {
        Object(orientation: Gtk.Orientation.HORIZONTAL, spacing: 6);
        this.halign = START;
        this.valign = START;
        get_style_context().add_class("epistola-parcel-pill");

        this.label.ellipsize = END;
        this.label.xalign = 0;
        pack_start(this.label, true, true, 0);

        this.steps.valign = CENTER;
        for (int i = 0; i < STEPS; i++) {
            var step = new Gtk.Box(HORIZONTAL, 0);
            step.get_style_context().add_class("epistola-parcel-step");
            this.steps.add(step);
        }
        pack_start(this.steps, false, false, 0);
        show_all();
    }

    public void update(Parcel parcel, GLib.DateTime now) {
        this.label.label = parcel.get_summary(now);
        this.tooltip_text = "%s · %s\n%s".printf(
            parcel.carrier, parcel.get_title(), this.label.label
        );
        set_state_class(this, parcel);

        int reached = parcel.status.get_step();
        // Nothing to show for a cancelled order
        this.steps.visible = (reached > 0);
        int i = 0;
        foreach (var step in this.steps.get_children()) {
            if (i++ < reached) {
                step.get_style_context().add_class("epistola-reached");
            } else {
                step.get_style_context().remove_class("epistola-reached");
            }
        }
    }

    internal static void set_state_class(Gtk.Widget widget, Parcel parcel) {
        var style = widget.get_style_context();
        style.remove_class("epistola-delivered");
        style.remove_class("epistola-delayed");
        style.remove_class("epistola-cancelled");
        if (parcel.status == DELIVERED) {
            style.add_class("epistola-delivered");
        } else if (parcel.status == CANCELLED) {
            style.add_class("epistola-cancelled");
        } else if (parcel.is_delayed) {
            style.add_class("epistola-delayed");
        }
    }

}

/** Line of steps from the order to the delivery. */
private class Parcels.Tracker : Gtk.Box {


    private const double RADIUS = 7;
    private const double LINE_WIDTH = 3;

    private int reached;


    public Tracker(Parcel parcel) {
        Object(orientation: Gtk.Orientation.VERTICAL, spacing: 2);
        this.reached = parcel.status.get_step();
        get_style_context().add_class("epistola-parcel-tracker");

        var line = new Gtk.DrawingArea();
        line.set_size_request(-1, (int) (RADIUS * 2 + 4));
        line.draw.connect(on_draw);
        pack_start(line, false, false, 0);

        var labels = new Gtk.Box(HORIZONTAL, 0);
        labels.homogeneous = true;
        Status[] steps = {
            ORDERED,
            SHIPPED,
            parcel.status == READY_FOR_PICKUP ? Status.READY_FOR_PICKUP
                                              : Status.OUT_FOR_DELIVERY,
            DELIVERED
        };
        for (int i = 0; i < steps.length; i++) {
            var label = new Gtk.Label(steps[i].to_label());
            label.ellipsize = END;
            label.tooltip_text = label.label;
            label.get_style_context().add_class(
                i < this.reached ? "epistola-reached" : "dim-label"
            );
            labels.pack_start(label, true, true, 0);
        }
        pack_start(labels, false, false, 0);
    }

    private bool on_draw(Gtk.Widget line, Cairo.Context cr) {
        double width = line.get_allocated_width();
        double y = line.get_allocated_height() / 2.0;
        double column = width / STEPS;
        bool rtl = (line.get_direction() == RTL);

        Gdk.RGBA done = { 0.1, 0.55, 0.33, 1 };
        Gdk.RGBA todo = line.get_style_context().get_color(line.get_state_flags());
        todo.alpha = 0.18;

        cr.set_line_width(LINE_WIDTH);
        for (int i = 0; i < STEPS; i++) {
            double x = column * (i + 0.5);
            double next = x + column;
            if (rtl) {
                x = width - x;
                next = width - next;
            }
            double side = rtl ? -RADIUS : RADIUS;
            if (i < STEPS - 1) {
                Gdk.cairo_set_source_rgba(cr, i + 1 < this.reached ? done : todo);
                cr.move_to(x + side, y);
                cr.line_to(next - side, y);
                cr.stroke();
            }
            if (i < this.reached) {
                Gdk.cairo_set_source_rgba(cr, done);
                cr.arc(x, y, RADIUS, 0, 2 * Math.PI);
                cr.fill();
            } else {
                Gdk.cairo_set_source_rgba(cr, todo);
                cr.arc(x, y, RADIUS - LINE_WIDTH / 2, 0, 2 * Math.PI);
                cr.stroke();
            }
        }
        return Gdk.EVENT_PROPAGATE;
    }

}

/**
 * Shows every parcel: those on their way, then the others.
 */
public class Parcels.Pane : Gtk.ScrolledWindow {


    /** Parcels no longer on their way to show at most. */
    private const int MAX_HISTORY = 50;


    /** An email about a parcel was chosen. */
    public signal void email_activated(Parcel parcel, Geary.EmailIdentifier id);


    private Store store;
    private Gtk.Box contents = new Gtk.Box(VERTICAL, 0);
    private bool show_history = false;

    // Email last opened, to keep its parcel highlighted
    private Geary.EmailIdentifier? opened = null;


    public Pane(Store store) {
        this.store = store;
        this.hscrollbar_policy = NEVER;
        get_style_context().add_class("epistola-parcels");
        this.contents.show();
        add(this.contents);

        this.store.changed.connect(on_changed);
        this.map.connect(update);
    }

    /** Forgets which parcel was opened. */
    public void reset() {
        this.opened = null;
        this.vadjustment.value = 0;
    }

    /** Shows the parcels as they are now. */
    public void update() {
        foreach (var child in this.contents.get_children()) {
            child.destroy();
        }

        var now = new GLib.DateTime.now_local();
        Gee.List<Parcel> active = this.store.get_active(now);
        // Translators: Title of the list of parcels on their way
        this.contents.add(new_title(_("Parcels on their way")));
        if (active.is_empty) {
            var none = new Gtk.Label(
                // Translators: Shown when no parcel is on its way
                _("No parcel on its way. They appear here when Amazon or a carrier writes to you.")
            );
            none.wrap = true;
            none.xalign = 0;
            none.get_style_context().add_class("dim-label");
            none.get_style_context().add_class("epistola-parcels-note");
            this.contents.add(none);
        } else {
            this.contents.add(new_list(active, now, false));
        }

        Gee.List<Parcel> history = this.store.get_history(now);
        if (!history.is_empty) {
            var expander = new Gtk.Expander(null);
            // Translators: Title of the list of parcels delivered or
            // cancelled, with their number
            expander.label_widget = new_title(_("History (%d)").printf(history.size));
            expander.get_style_context().add_class("epistola-parcels-history");
            expander.expanded = this.show_history;
            expander.notify["expanded"].connect(() => {
                this.show_history = expander.expanded;
            });
            if (history.size > MAX_HISTORY) {
                history = history.slice(0, MAX_HISTORY);
            }
            expander.add(new_list(history, now, true));
            this.contents.add(expander);
        }
        this.contents.show_all();
    }

    private Gtk.Label new_title(string text) {
        var title = new Gtk.Label(text);
        title.xalign = 0;
        title.get_style_context().add_class("epistola-parcels-title");
        return title;
    }

    private Gtk.ListBox new_list(Gee.List<Parcel> parcels,
                                 GLib.DateTime now,
                                 bool compact) {
        var list = new Gtk.ListBox();
        list.selection_mode = NONE;
        foreach (var parcel in parcels) {
            list.add(new_row(parcel, now, compact));
        }
        list.row_activated.connect((row) => {
            Parcel parcel = parcels[row.get_index()];
            open(parcel, parcel.entries.last().id);
        });
        return list;
    }

    private Gtk.ListBoxRow new_row(Parcel parcel, GLib.DateTime now, bool compact) {
        var box = new Gtk.Box(VERTICAL, 4);

        var header = new Gtk.Box(HORIZONTAL, 8);
        var carrier = new Gtk.Label(parcel.carrier);
        carrier.xalign = 0;
        carrier.ellipsize = END;
        carrier.get_style_context().add_class("epistola-parcel-carrier");
        header.pack_start(carrier, true, true, 0);

        string? badge_text = get_badge(parcel, now);
        if (badge_text != null) {
            var badge = new Gtk.Label(badge_text);
            badge.valign = CENTER;
            badge.get_style_context().add_class("epistola-parcel-badge");
            Pill.set_state_class(badge, parcel);
            header.pack_end(badge, false, false, 0);
        }
        box.add(header);

        var title = new Gtk.Label(parcel.get_title());
        title.xalign = 0;
        title.ellipsize = END;
        title.tooltip_text = (parcel.reference != null)
            ? "%s\n%s".printf(parcel.get_title(), parcel.reference)
            : parcel.get_title();
        box.add(title);

        if (!compact) {
            box.add(new Tracker(parcel));
        }
        if (parcel.entries.size > 1) {
            box.add(new_email_links(parcel));
        }

        var row = new Gtk.ListBoxRow();
        row.add(box);
        foreach (var entry in parcel.entries) {
            if (this.opened != null && entry.id.equal_to(this.opened)) {
                row.get_style_context().add_class("geary-active");
            }
        }
        return row;
    }

    /** Text on the right of a parcel: its day, or how it ended. */
    private string? get_badge(Parcel parcel, GLib.DateTime now) {
        if (parcel.status == CANCELLED) {
            return parcel.status.to_label();
        }
        if (parcel.status == DELIVERED) {
            return capitalise(Parcel.format_day(parcel.updated, now, false));
        }
        if (parcel.status == READY_FOR_PICKUP && parcel.expected != null) {
            // Translators: Last day to pick up a parcel
            return _("Before %s").printf(
                Parcel.format_day(parcel.expected, now, true)
            );
        }
        string? day = parcel.get_day_label(now);
        if (day != null) {
            return capitalise(day);
        }
        // Translators: Shown next to a parcel whose delivery is late
        return parcel.is_delayed ? _("Delayed") : null;
    }

    /** "tomorrow" is on its own in a badge, not in a sentence. */
    private string capitalise(string text) {
        return text.get_char(0).totitle().to_string() +
            text.substring(text.index_of_nth_char(1));
    }

    /** "3 emails: ordered → shipped → …", each opening its email. */
    private Gtk.Label new_email_links(Parcel parcel) {
        var links = new GLib.StringBuilder();
        for (int i = 0; i < parcel.entries.size; i++) {
            if (i > 0) {
                links.append(" → ");
            }
            links.append_printf(
                "<a href=\"%d\">%s</a>",
                i,
                GLib.Markup.escape_text(
                    parcel.entries[i].notice.status.to_label().down()
                )
            );
        }
        int count = parcel.entries.size;
        var label = new Gtk.Label(null);
        label.set_markup(
            // Translators: Number of email about a parcel, then the
            // step each one is about
            ngettext("%d email: %s", "%d emails: %s", count).printf(
                count, links.str
            )
        );
        label.xalign = 0;
        label.wrap = true;
        label.track_visited_links = false;
        label.get_style_context().add_class("epistola-parcel-emails");
        label.activate_link.connect((uri) => {
            open(parcel, parcel.entries[int.parse(uri)].id);
            return Gdk.EVENT_STOP;
        });
        return label;
    }

    private void open(Parcel parcel, Geary.EmailIdentifier id) {
        this.opened = id;
        // Not now: this removes the row being clicked
        GLib.Idle.add(() => {
            update();
            return GLib.Source.REMOVE;
        });
        email_activated(parcel, id);
    }

    private void on_changed() {
        if (get_mapped()) {
            update();
        }
    }

}
