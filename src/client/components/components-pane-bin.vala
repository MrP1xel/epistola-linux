/*
 * Local patch: user-resizable panes.
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later).  See the COPYING file in this distribution.
 */

/**
 * A bin whose natural width is set by the user.
 *
 * Hdy.Leaflet gives non-expanding children their natural width, so
 * changing {@link pane_width} resizes the pane. Its minimum width is
 * still that of its child, so the pane never gets smaller than its
 * content allows.
 */
public class Components.PaneBin : Gtk.Bin {

    /** The width the pane asks for, in pixels. */
    public int pane_width {
        get { return this._pane_width; }
        set {
            if (this._pane_width != value) {
                this._pane_width = value;
                queue_resize();
            }
        }
    }
    private int _pane_width = 200;

    /** Returns the smallest width the child can be given. */
    public int get_child_minimum_width() {
        int minimum = 0;
        int natural = 0;
        Gtk.Widget? child = get_child();
        if (child != null && child.visible) {
            child.get_preferred_width(out minimum, out natural);
        }
        return minimum;
    }

    public override void get_preferred_width(out int minimum_size,
                                             out int natural_size) {
        minimum_size = get_child_minimum_width();
        natural_size = int.max(minimum_size, this._pane_width);
    }

    public override void get_preferred_width_for_height(int height,
                                                        out int minimum_size,
                                                        out int natural_size) {
        get_preferred_width(out minimum_size, out natural_size);
    }

}

/**
 * A grab handle between two panes, dragged to resize the left pane.
 */
public class Components.PaneHandle : Gtk.EventBox {

    /** Fired while dragging with the requested new width. */
    public signal void resize_requested(int width);

    /** Fired when a drag ends. */
    public signal void resize_finished();

    /** The pane this handle resizes. */
    public Components.PaneBin? pane { get; set; default = null; }

    private Gtk.GestureDrag drag;
    private double start_x = 0;
    private int start_width = 0;

    construct {
        this.visible_window = false;
        this.above_child = true;
        add_events(
            Gdk.EventMask.BUTTON_PRESS_MASK |
            Gdk.EventMask.BUTTON_RELEASE_MASK |
            Gdk.EventMask.POINTER_MOTION_MASK |
            Gdk.EventMask.ENTER_NOTIFY_MASK |
            Gdk.EventMask.LEAVE_NOTIFY_MASK
        );

        this.drag = new Gtk.GestureDrag(this);
        this.drag.set_button(Gdk.BUTTON_PRIMARY);
        this.drag.drag_begin.connect(on_drag_begin);
        this.drag.drag_update.connect(on_drag_update);
        this.drag.drag_end.connect(on_drag_end);

        // The input-only window of an above-child EventBox has its
        // own cursor, set it once it exists.
        this.map.connect_after(() => {
            set_cursor_on_event_window();
        });
    }

    private void set_cursor_on_event_window() {
        Gdk.Window? parent_window = get_window();
        if (parent_window == null) {
            return;
        }
        var cursor = new Gdk.Cursor.from_name(get_display(), "col-resize");
        foreach (Gdk.Window child in parent_window.get_children()) {
            void* data = null;
            child.get_user_data(out data);
            if (data == (void*) this) {
                child.set_cursor(cursor);
            }
        }
    }

    private bool get_root_x(out double x) {
        x = 0;
        Gdk.EventSequence? sequence = this.drag.get_current_sequence();
        Gdk.Event? event = this.drag.get_last_event(sequence);
        double y = 0;
        return event != null && event.get_root_coords(out x, out y);
    }

    private void on_drag_begin(double x, double y) {
        if (this.pane == null || !get_root_x(out this.start_x)) {
            this.drag.set_state(Gtk.EventSequenceState.DENIED);
            return;
        }
        this.start_width = this.pane.get_allocated_width();
        this.drag.set_state(Gtk.EventSequenceState.CLAIMED);
    }

    private void on_drag_update(double offset_x, double offset_y) {
        double current_x = 0;
        if (this.pane != null && get_root_x(out current_x)) {
            int delta = (int) Math.round(current_x - this.start_x);
            if (get_direction() == Gtk.TextDirection.RTL) {
                delta = -delta;
            }
            resize_requested(this.start_width + delta);
        }
    }

    private void on_drag_end(double offset_x, double offset_y) {
        resize_finished();
    }

}
