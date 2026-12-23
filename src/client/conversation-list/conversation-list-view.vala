/*
 * Copyright © 2022 John Renner <john@jrenner.net>
 * Copyright © 2022 Cédric Bellegarde <cedric.bellegarde@adishatz.org>
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Represents in folder conversations list.
 *
 */
[GtkTemplate (ui = "/org/gnome/Geary/conversation-list-view.ui")]
public class ConversationList.View : Gtk.ScrolledWindow, Geary.BaseInterface {
    /**
     * The fields that must be available on any ConversationMonitor
     * passed to ConversationList.View
     */
    public const Geary.Email.Field REQUIRED_FIELDS = (
        Geary.Email.Field.ENVELOPE |
        Geary.Email.Field.FLAGS |
        Geary.Email.Field.PROPERTIES
    );

    [CCode(notify = false)]
    public bool selection_mode_enabled {
        get {
            return this.list.get_selection_mode() == Gtk.SelectionMode.MULTIPLE;
        }
        set {
            Gtk.SelectionMode mode = value ? Gtk.SelectionMode.MULTIPLE : Gtk.SelectionMode.SINGLE;
            if (this.list.get_selection_mode() != mode) {
                this.list.set_selection_mode(mode);
                notify_property("selection-mode-enabled");
            }
        }
    }

    public Gee.Set<Geary.App.Conversation> selected {
        get; set; default = new Gee.HashSet<Geary.App.Conversation>();
    }

    private Application.Configuration config;

    private Gtk.GestureMultiPress press_gesture;
    private Gtk.GestureLongPress long_press_gesture;
    private Gtk.EventControllerKey key_event_controller;
    private Gdk.ModifierType last_modifier_type;

    [GtkChild] private unowned Gtk.ListBox list;

    /*
     * Use to restore selected row when exiting selection/edition
     */
    private Gtk.ListBoxRow? to_restore_row = null;

    public View(Application.Configuration config) {
        this.config = config;

        this.notify["selection-mode-enabled"].connect(on_selection_mode_changed);

        this.list.selected_rows_changed.connect(on_selected_rows_changed);
        this.list.row_activated.connect(on_row_activated);

        this.list.set_header_func(header_func);

        this.vadjustment.value_changed.connect(maybe_load_more);
        this.vadjustment.value_changed.connect(update_visible_conversations);

        this.press_gesture = new Gtk.GestureMultiPress(this.list);
        this.press_gesture.set_button(0);
        this.press_gesture.released.connect(on_press_gesture_released);

        this.long_press_gesture = new Gtk.GestureLongPress(this.list);
        this.long_press_gesture.propagation_phase = CAPTURE;
        this.long_press_gesture.pressed.connect((n_press, x, y) => {
            Row? row = (Row) this.list.get_row_at_y((int) y);
            if (row != null) {
                this.list.unselect_all();
                this.selection_mode_enabled = true;
            }
        });

        this.key_event_controller = new Gtk.EventControllerKey(this.list);
        this.key_event_controller.key_pressed.connect(on_key_event_controller_key_pressed);

        Gtk.drag_source_set(this.list, Gdk.ModifierType.BUTTON1_MASK, FolderList.Tree.TARGET_ENTRY_LIST,
            Gdk.DragAction.COPY | Gdk.DragAction.MOVE);
        this.list.drag_begin.connect(on_drag_begin);
        this.list.drag_end.connect(on_drag_end);
    }

    static construct {
        set_css_name("conversation-list");
    }

    // -------
    //   UI
    // -------
    private void header_func(Gtk.ListBoxRow row, Gtk.ListBoxRow? before) {
        if (before != null) {
            var sep = new Gtk.Separator(Gtk.Orientation.HORIZONTAL);
            sep.show();
            row.set_header(sep);
        }
    }

    public override void get_preferred_width(out int minimum_size, out int natural_size) {
        minimum_size = 250;
        natural_size = 380;
    }

    /**
     * Updates the display of the received time on each list row.
     *
     * Because the received time is displayed as relative to the current time,
     * it must be periodically updated. ConversationList.View does not do this
     * automatically but instead it must be externally scheduled
     */
    public void refresh_times() {
        this.list.foreach((child) => {
            var row = (Row) child;
            row.refresh_time();
            // "tomorrow" becomes "today" at midnight
            row.update_parcel();
        });
    }

    private Parcels.Store? parcels = null;

    /** Sets where rows find the state of the parcels. */
    internal void set_parcels(Parcels.Store parcels) {
        this.parcels = parcels;
        parcels.changed.connect(() => {
            this.list.foreach((child) => {
                ((Row) child).update_parcel();
            });
        });
    }

    /**
     * Whether conversations are never opened on their own, whatever
     * the preferences say.
     */
    internal bool inhibit_autoselect { get; set; default = false; }

    private bool can_autoselect {
        get { return this.config.autoselect && !this.inhibit_autoselect; }
    }

    // -------------------
    //  Model Management
    // -------------------

    /**
     * The currently bound model
     */
    private Model? model;

    // Local patch (geary-customized): rows show their account
    private bool show_account = false;

    /**
     * Set the conversation monitor which the listview is displaying
     */
    public void set_monitor(Geary.App.ConversationMonitor? monitor) {
        var monitors = new Gee.ArrayList<Geary.App.ConversationMonitor>();
        if (monitor != null) {
            monitors.add(monitor);
        }
        set_monitors(monitors, false);
    }

    /**
     * Local patch (geary-customized): shows the conversations of
     * several monitors, one per account, merged in one list. With
     * show_account, each row shows the account it belongs to.
     */
    public void set_monitors(Gee.Collection<Geary.App.ConversationMonitor> monitors,
                             bool show_account) {
        this.show_account = show_account;
        this.filter_loaded_count = 0;
        this.filter_stalled = 0;
        if (this.model != null) {
            this.model.conversations_loaded.disconnect(on_conversations_loaded);
            this.model.conversations_removed.disconnect(on_conversations_removed);
            this.model.conversation_updated.disconnect(on_conversation_updated);
        }
        if (monitors.is_empty) {
            this.model = null;
            this.list.bind_model(null, row_factory);
        } else {
            this.model = new Model.merged(monitors);
            this.list.bind_model(this.model, row_factory);
            this.model.conversations_loaded.connect(on_conversations_loaded);
            this.model.conversations_removed.connect(on_conversations_removed);
            this.model.conversation_updated.connect(on_conversation_updated);
        }
    }

    /**
     * Attempt to load more conversations from the current monitor
     */
    public void load_more(int request) {
        if (model != null) {
            model.load_more(request);
        }
    }

    public void scroll(Gtk.ScrollType scroll_type) {
        Gtk.ListBoxRow row = this.list.get_selected_row();

        if (row == null) {
            return;
        }

        int index = row.get_index();
        if (scroll_type == Gtk.ScrollType.STEP_UP) {
            row = this.list.get_row_at_index(index - 1);
        } else {
            row = this.list.get_row_at_index(index + 1);
        }

        if (row != null) {
            this.list.select_row(row);
        }
    }

    private Gtk.Widget row_factory(Object convo_obj) {
        var convo = (Geary.App.Conversation) convo_obj;
        var row = new Row(
            config, convo, this.selection_mode_enabled, this.parcels
        );
        if (this.show_account) {
            row.show_account();
        }
        row.toggle_flag.connect(on_toggle_flags);
        row.toggle_selection.connect(on_toggle_selection);
        row.move_requested.connect(on_move_requested);
        return row;
    }


    // --------------------
    //  Right-click Popup
    // --------------------
    private void context_menu(Row row, Gdk.Rectangle? rect=null) {
        if (!row.is_selected()) {
            this.list.unselect_all();
            this.list.select_row(row);
        }

        var popup_menu = construct_popover(row, this.list.get_selected_rows().length());
        if (rect != null) {
            popup_menu.set_pointing_to(rect);
        }
        popup_menu.popup();
    }

    private Gtk.Popover construct_popover(Row row, uint selection_size) {
        GLib.Menu context_menu_model = new GLib.Menu();
        var main = get_toplevel() as Application.MainWindow;

        if (main != null) {
            if (!main.is_shift_down) {
                context_menu_model.append(
                    /// Translators: Context menu item
                    ngettext(
                        "Move conversation to _Trash",
                        "Move conversations to _Trash",
                        selection_size
                    ),
                    Action.Window.prefix(
                        Application.MainWindow.ACTION_TRASH_CONVERSATION
                    )
                );
            } else {
                context_menu_model.append(
                    /// Translators: Context menu item
                    ngettext(
                        "_Delete conversation",
                        "_Delete conversations",
                        selection_size
                    ),
                    Action.Window.prefix(
                        Application.MainWindow.ACTION_DELETE_CONVERSATION
                    )
                );
            }
        }

        if (row.conversation.is_unread()) {
            context_menu_model.append(
                _("Mark as _Read"),
                Action.Window.prefix(
                    Application.MainWindow.ACTION_MARK_AS_READ
                )
            );
        }

        if (row.conversation.has_any_read_message()) {
            context_menu_model.append(
                _("Mark as _Unread"),
                Action.Window.prefix(
                    Application.MainWindow.ACTION_MARK_AS_UNREAD
                )
            );
        }

        if (row.conversation.is_flagged()) {
            context_menu_model.append(
                _("U_nstar"),
                Action.Window.prefix(
                    Application.MainWindow.ACTION_MARK_AS_UNSTARRED
                )
            );
        } else {
            context_menu_model.append(
                _("_Star"),
                Action.Window.prefix(
                    Application.MainWindow.ACTION_MARK_AS_STARRED
                )
            );
        }

        // Local patch (geary-customized): "Important" tag
        if (row.conversation.is_important()) {
            context_menu_model.append(
                _("Remove the _Important tag"),
                Action.Window.prefix(
                    Application.MainWindow.ACTION_MARK_AS_UNIMPORTANT
                )
            );
        } else {
            context_menu_model.append(
                _("Mark as _Important"),
                Action.Window.prefix(
                    Application.MainWindow.ACTION_MARK_AS_IMPORTANT
                )
            );
        }

        if ((row.conversation.base_folder.used_as != ARCHIVE) &&
            (row.conversation.base_folder.used_as != ALL_MAIL)) {
                context_menu_model.append(
                    ngettext(
                        "_Archive conversation",
                        "_Archive conversations",
                        selection_size
                    ),
                    Action.Window.prefix(
                        Application.MainWindow.ACTION_ARCHIVE_CONVERSATION
                    )
                );
        }

        Menu actions_section = new Menu();
        actions_section.append(
            _("_Reply"),
            Action.Window.prefix(
                Application.MainWindow.ACTION_REPLY_CONVERSATION
            )
        );
        actions_section.append(
            _("R_eply All"),
            Action.Window.prefix(
                Application.MainWindow.ACTION_REPLY_ALL_CONVERSATION
            )
        );
        actions_section.append(
            _("_Forward"),
            Action.Window.prefix(
                Application.MainWindow.ACTION_FORWARD_CONVERSATION
            )
        );
        context_menu_model.append_section(null, actions_section);

        // Use a popover rather than a regular context menu since
        // the latter grabs the event queue, so the MainWindow
        // will not receive events if the user releases Shift,
        // making the trash/delete header bar state wrong.
        Gtk.Popover context_menu = new Gtk.Popover.from_model(
            row, context_menu_model
        );

        return context_menu;
    }

    // -------------------
    //  Selection
    // -------------------

    /**
     * Emitted when one or more conversations are selected
     */
    public signal void conversations_selected(Gee.Set<Geary.App.Conversation> selected);

    /**
     * Emitted when one conversation is activated
     */
    public signal void conversation_activated(Geary.App.Conversation activated,
                                              uint button);

    /**
     * Gets the conversations represented by the current selection in the ListBox
     */
    public Gee.Set<Geary.App.Conversation> get_selected_conversations() {
        var selected = new Gee.HashSet<Geary.App.Conversation>();

        foreach (var row in this.list.get_selected_rows()) {
            selected.add(((Row) row).conversation);
        }
        return selected;
    }

    /**
     * Selects the rows for a given collection of conversations
     *
     * If a conversation is not present in the ListBox, it is ignored.
     */
    public void select_conversations(Gee.Collection<Geary.App.Conversation> selection) {
        this.list.foreach((child) => {
            var row = (Row) child;
            Geary.App.Conversation conversation = row.conversation;
            if (selection.contains(conversation)) {
                this.list.select_row(row);
            }
        });
    }

    /**
     * Selects all conversations
     */
    public void select_all() {
        this.selection_mode_enabled = true;
        this.list.select_all();
    }

    /**
     * Unselects all conversations
     */
    public void unselect_all() {
        this.list.unselect_all();
    }

    private bool selection_changed(Gee.Set<Geary.App.Conversation> selection) {
        bool changed = this.selected.size != selection.size;
        if (changed) {
            return true;
        }
        foreach (Geary.App.Conversation conversation in selection) {
            if (!this.selected.contains(conversation)) {
                changed = true;
            }
        }
        return changed;
    }

    private void restore_row() {
        if (this.to_restore_row != null) {
            // Workaround GTK issue, activating/selecting row while model is
            // updated scrolls to top
            GLib.Timeout.add(100, () => {
                this.to_restore_row.activate();
                this.to_restore_row = null;
                return false;
            });
        }
    }

    // -----------------
    //  Button Actions
    // ----------------

    /**
     * Emitted when the user expresses intent to update the flags on a set of conversations
     */
    public signal void mark_conversations(Gee.Collection<Geary.App.Conversation> conversations,
                                          Geary.NamedFlag flag);


    private void on_toggle_flags(ConversationList.Row row, Geary.NamedFlag flag) {
        if (row.is_selected()) {
            mark_conversations(this.selected, flag);
        } else {
            mark_conversations(Geary.Collection.single(row.conversation), flag);
        }
    }

    /**
     * Emitted when the user asks to move conversations to a special
     * folder (archive or trash) from a row's hover buttons.
     */
    public signal void move_conversations_special(
        Gee.Collection<Geary.App.Conversation> conversations,
        Geary.Folder.SpecialUse destination
    );

    private void on_move_requested(ConversationList.Row row,
                                   Geary.Folder.SpecialUse destination) {
        if (row.is_selected()) {
            move_conversations_special(this.selected, destination);
        } else {
            move_conversations_special(
                Geary.Collection.single(row.conversation), destination
            );
        }
    }

    private void on_toggle_selection(ConversationList.Row row, bool active) {
        if (active) {
            this.list.select_row(row);
        } else {
            this.list.unselect_row(row);
        }
    }

    // ----------------
    //  Visibility
    // ---------------

    /**
     * If the number of pixels between the bottom of the viewport and the bottom of
     * of the listbox is less than LOAD_MORE_THRESHOLD, request more from the
     * monitor.
     */
    private double LOAD_MORE_THRESHOLD = 100;
    private int LOAD_MORE_COUNT = 50;

    /**
     * Called on scroll to possibly load more conversations from the model
     */
    private void maybe_load_more(Gtk.Adjustment adjustment) {
        double upper = adjustment.get_upper();
        double threshold = upper - adjustment.page_size - LOAD_MORE_THRESHOLD;

        if (this.is_visible() && adjustment.get_value() >= threshold) {
            this.load_more(LOAD_MORE_COUNT);
        }
    }

    /**
     * Time in milliseconds to delay updating the set of visible conversations.
     * If another update is triggered during this delay, it will be discarded
     * and the delay begins again.
     */
    private int VISIBILITY_UPDATE_DELAY_MS = 1000;

	/**
	 * The set of all conversations currently displayed in the viewport
	 */
    public Gee.Set<Geary.App.Conversation> visible_conversations {get; private set; default = new Gee.HashSet<Geary.App.Conversation>(); }
    private Geary.Scheduler.Scheduled? scheduled_visible_update;

    /**
     * Called on scroll to update the set of visible conversations
     */
    private void update_visible_conversations() {
        if(scheduled_visible_update != null) {
            scheduled_visible_update.cancel();
        }

        scheduled_visible_update = Geary.Scheduler.after_msec(VISIBILITY_UPDATE_DELAY_MS, () => {
            var visible = new Gee.HashSet<Geary.App.Conversation>();
            Gtk.ListBoxRow? first = this.list.get_row_at_y((int) this.vadjustment.value);

            if (first == null) {
                this.visible_conversations = visible;
                return Source.REMOVE;
            }

            uint start_index = ((uint) first.get_index());
            uint end_index = uint.min(
                // Assume that all messages are the same height
                start_index + (uint) (this.vadjustment.page_size / first.get_allocated_height()),
                this.model.get_n_items()
            );

            for (uint i = start_index; i < end_index; i++) {
                visible_conversations.add(
                    this.model.get_item(i) as Geary.App.Conversation
                );
            }

            this.visible_conversations = visible;
            return Source.REMOVE;
        }, GLib.Priority.DEFAULT_IDLE);
    }

    // ------------
    // Model
    // ------------
    private bool should_inhibit_autoactivate = false;

    /**
     * Informs the listbox to suppress autoactivate behavior on the next update
     */
    public void inhibit_next_autoselect() {
        should_inhibit_autoactivate = true;
    }

    /**
     * Find a selectable conversation near current selection
     */
    private Gtk.ListBoxRow? get_next_conversation(bool asc=true) {
        int index = asc ? 0 : int.MAX;
        GLib.List<unowned Gtk.ListBoxRow> selected_rows;

        selected_rows = this.list.get_selected_rows();
        if (selected_rows.length() == 0 ) {
            return null;
        }

        foreach (var row in selected_rows) {
            if ((asc && row.get_index() > index) ||
                (!asc && row.get_index() < index)) {
                index = row.get_index();
            }
        }
        if (asc) {
            index += 1;
        } else {
            index -= 1;
        }
        Gtk.ListBoxRow? row = this.list.get_row_at_index(index);
        return row != null || !asc ? row : get_next_conversation(false);
    }

    // ---------------------------------------------------------------
    //  Local patch (geary-customized): filter the list (unread,
    //  starred, important)
    // ---------------------------------------------------------------

    public enum FilterMode {
        ALL, UNREAD, STARRED, IMPORTANT;
    }

    /** Smallest number of rows to show before loading more. */
    private const int FILTER_MIN_VISIBLE = 25;
    /** Stop loading more conversations past this number. */
    private const uint FILTER_MAX_LOADED = 2000;
    /** Stop after this many loads in a row that brought nothing new. */
    private const uint FILTER_MAX_STALLED = 8;

    private FilterMode filter_mode = FilterMode.ALL;
    // The conversation opened while it matched the filter: it stays
    // visible until another one is opened or the filter changes.
    private Geary.App.Conversation? filter_pinned = null;
    private uint filter_loaded_count = 0;
    private uint filter_stalled = 0;

    public void set_filter_mode(FilterMode mode) {
        this.filter_mode = mode;
        this.filter_pinned = null;
        this.filter_loaded_count = 0;
        this.filter_stalled = 0;
        if (mode == FilterMode.ALL) {
            this.list.set_filter_func(null);
        } else {
            this.list.set_filter_func(filter_func);
        }
        this.list.invalidate_filter();

        // Close the open conversation if the new filter hides it,
        // else keep it visible while it is read
        foreach (var selected in this.list.get_selected_rows()) {
            if (!selected.get_child_visible()) {
                this.list.unselect_all();
                break;
            }
        }
        pin_selected_conversation();
        maybe_load_more_filtered();
    }

    private void pin_selected_conversation() {
        this.filter_pinned = null;
        var rows = this.list.get_selected_rows();
        if (rows.length() == 1) {
            var row = rows.data as Row;
            if (row != null && matches_filter(row.conversation)) {
                this.filter_pinned = row.conversation;
            }
        }
    }

    private bool filter_func(Gtk.ListBoxRow widget) {
        var row = widget as Row;
        if (row == null) {
            return true;
        }
        // Keep the open conversation visible while it is read, for
        // example with the "Unread" filter on, but only if it matched
        // the filter when it was opened.
        if (row.conversation == this.filter_pinned && row.is_selected()) {
            return true;
        }
        return matches_filter(row.conversation);
    }

    private bool matches_filter(Geary.App.Conversation conversation) {
        switch (this.filter_mode) {
        case FilterMode.UNREAD:
            return conversation.is_unread();
        case FilterMode.STARRED:
            return conversation.is_flagged();
        case FilterMode.IMPORTANT:
            return conversation.is_important();
        default:
            return true;
        }
    }

    /**
     * Loads more conversations while the filter leaves too few rows
     * on screen, since scrolling can't trigger it then.
     */
    private void maybe_load_more_filtered() {
        if (this.filter_mode == FilterMode.ALL ||
            this.model == null ||
            this.model.is_scanning) {
            // When scanning, this is called again once finished
            return;
        }
        uint loaded = this.model.get_n_items();
        if (loaded != this.filter_loaded_count) {
            this.filter_loaded_count = loaded;
            this.filter_stalled = 0;
        } else if (++this.filter_stalled > FILTER_MAX_STALLED) {
            return;
        }
        int visible = 0;
        foreach (var child in this.list.get_children()) {
            if (child.get_child_visible()) {
                visible++;
            }
        }
        if (visible >= FILTER_MIN_VISIBLE || loaded >= FILTER_MAX_LOADED) {
            return;
        }
        foreach (var monitor in this.model.monitors) {
            if (monitor.can_load_more && may_have_more_matches(monitor)) {
                monitor.min_window_count = monitor.size + LOAD_MORE_COUNT;
            }
        }
    }

    /**
     * Whether older email of a monitor can match the filter: not when
     * all of the unread email its folder announces is already here.
     */
    private bool may_have_more_matches(Geary.App.ConversationMonitor monitor) {
        if (this.filter_mode != FilterMode.UNREAD ||
            monitor.base_folder.used_as == SEARCH) {
            return true;
        }
        int found = 0;
        foreach (var conversation in this.model.items) {
            if (conversation.base_folder == monitor.base_folder &&
                conversation.is_unread()) {
                foreach (var email in conversation.get_emails(NONE, IN_FOLDER)) {
                    if (email.email_flags != null &&
                        email.email_flags.is_unread()) {
                        found++;
                    }
                }
            }
        }
        return found < monitor.base_folder.properties.email_unread;
    }

    private void on_conversations_loaded() {
        maybe_load_more_filtered();
        // Local patch (geary-customized): opening an email marks it as
        // read, so each visit to a list of unread email would use one up
        if (this.can_autoselect &&
            this.filter_mode != FilterMode.UNREAD &&
            !this.should_inhibit_autoactivate &&
            this.list.get_selected_rows().length() == 0) {

            // Never open an email the filter hides
            foreach (var child in this.list.get_children()) {
                var row = child as Gtk.ListBoxRow;
                if (row != null && row.get_child_visible()) {
                    this.list.select_row(row);
                    break;
                }
            }
        }

        this.should_inhibit_autoactivate = false;
    }

    /*
     * Select next conversation
     */
    private void on_conversations_removed(bool start) {
        // Before model update, just find a conversation
        if (this.can_autoselect && start) {
            this.to_restore_row = get_next_conversation();
        // If in selection mode, leaving will do the job
        } else if (this.selection_mode_enabled) {
            this.selection_mode_enabled = false;
        // Set next conversation
        } else if (this.can_autoselect &&
                   this.list.get_selected_rows().length() == 0) {
            restore_row();
        }
    }

    /*
     * Update conversation row
     */
    private void on_conversation_updated(Geary.App.Conversation convo) {
        this.list.foreach((child) => {
            var row = (Row) child;
            if (convo == row.conversation) {
                row.update();
            }
        });
    }

    // ----------
    // Gestures
    // ----------

    private void on_press_gesture_released(int n_press, double x, double y) {
        var row = (Row) this.list.get_row_at_y((int) y);

        if (row == null)
            return;

        var button = this.press_gesture.get_current_button();
        if (button == 1) {
            Gdk.EventSequence sequence = this.press_gesture.get_current_sequence();
            Gdk.Event event = this.press_gesture.get_last_event(sequence);
            event.get_state(out this.last_modifier_type);
            if (!this.selection_mode_enabled) {
                if ((this.last_modifier_type & Gdk.ModifierType.SHIFT_MASK) ==
                        Gdk.ModifierType.SHIFT_MASK ||
                    (this.last_modifier_type & Gdk.ModifierType.CONTROL_MASK) ==
                        Gdk.ModifierType.CONTROL_MASK) {
                    this.selection_mode_enabled = true;
                } else {
                    conversation_activated(((Row) row).conversation, 1);
                }
            }
        } else if (button == 2) {
            conversation_activated(row.conversation, 2);
        } else if (button == 3) {
            var rect = Gdk.Rectangle();
            row.translate_coordinates(this.list, 0, 0, out rect.x, out rect.y);
            rect.x = (int) x;
            rect.y = (int) y - rect.y;
            rect.width = rect.height = 0;
            context_menu(row, rect);
        }
    }

    private bool on_key_event_controller_key_pressed(uint keyval, uint keycode, Gdk.ModifierType modifier_type) {
        switch (keyval) {
        case Gdk.Key.Up:
        case Gdk.Key.Down:
            if ((modifier_type & Gdk.ModifierType.SHIFT_MASK) ==
                    Gdk.ModifierType.SHIFT_MASK) {
                this.selection_mode_enabled = true;
            }
            break;
        case Gdk.Key.Escape:
            if (this.selection_mode_enabled) {
                this.selection_mode_enabled = false;
                return true;
            }
            break;
        }
        return false;
    }


	/**
	 * Widgets used as drag icons have to be explicitly destroyed after the drag
	 * so we track the widget as a private member
	 */
    private Row? drag_widget = null;

    private void on_drag_begin(Gdk.DragContext ctx) {
        int screen_x, screen_y;
        Gdk.ModifierType _modifier;

        this.get_window().get_device_position(ctx.get_device(), out screen_x, out screen_y, out _modifier);

        // If the user has a selection but drags starting from an unselected
        // row, we need to set the selection to that row
        Row? row = this.list.get_row_at_y(screen_y + (int) this.vadjustment.value) as Row?;
        if (row != null && !row.is_selected()) {
            this.list.unselect_all();
            this.list.select_row(row);
        }

        this.drag_widget = new Row(this.config, row.conversation, false);
        this.drag_widget.width_request = row.get_allocated_width();
        this.drag_widget.get_style_context().add_class("drag-n-drop");
        this.drag_widget.visible = true;

        int hot_x, hot_y;
        this.translate_coordinates(row, screen_x, screen_y, out hot_x, out hot_y);
        Gtk.drag_set_icon_widget(ctx, this.drag_widget, hot_x, hot_y);
    }

    private void on_drag_end(Gdk.DragContext ctx) {
        if (this.drag_widget != null) {
            this.drag_widget.destroy();
            this.drag_widget = null;
        }
    }

    private void on_selected_rows_changed() {
        if (this.filter_mode != FilterMode.ALL) {
            // Pin the newly opened conversation, and hide the previous
            // one if it no longer matches
            this.filter_pinned = null;
            pin_selected_conversation();
            this.list.invalidate_filter();
        }
        var selected = get_selected_conversations();

        if (!selection_changed(selected)) {
            return;
        }

        this.selected = selected;
        if (this.selected.size > 0 || this.to_restore_row == null) {
            conversations_selected(this.selected);
        }
    }

    private void on_row_activated() {
        var row = this.list.get_selected_row();
        if (row != null) {
            conversation_activated(((Row) row).conversation, 1);
        }
    }

    private void on_selection_mode_changed() {
        this.list.foreach((child) => {
            var row = (Row) child;
            row.set_selection_enabled(this.selection_mode_enabled);
        });

        if (this.selection_mode_enabled) {
            this.to_restore_row = this.list.get_selected_row();
        } else {
            restore_row();
        }
    }
}
