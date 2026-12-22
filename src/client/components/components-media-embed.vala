/*
 * Copyright 2026 geary-customized contributors
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Local patch (geary-customized): a YouTube video or Google Maps map
 * shown under an email that links to it.
 *
 * The player runs in its own web view, apart from the email's, with
 * a private (ephemeral) web context: no cookies are kept. Links
 * clicked inside it open in the web browser. Scrolling over it
 * scrolls the conversation; Ctrl+scroll reaches the map or player.
 */
public class Components.MediaEmbed : Gtk.Box {

    /** Largest width of a video, in pixels. */
    private const int MAX_VIDEO_WIDTH = 640;
    private const int MAP_HEIGHT = 320;
    /** Referrer of the player and origin of the map page: YouTube
     * refuses embeds without a referrer ("error 153"). */
    private const string BASE_URI = "https://localhost/";

    private static WebKit.WebContext? context = null;

    private static WebKit.WebContext get_context() {
        if (MediaEmbed.context == null) {
            MediaEmbed.context = new WebKit.WebContext.ephemeral();
        }
        return MediaEmbed.context;
    }

    public MediaLinks.Link link { get; construct; }

    private Gtk.Box content = new Gtk.Box(Gtk.Orientation.VERTICAL, 0);
    private WebKit.WebView? view = null;
    private int current_height = 0;


    public MediaEmbed(MediaLinks.Link link, bool load_now) {
        Object(
            link: link,
            orientation: Gtk.Orientation.VERTICAL,
            spacing: 4
        );
        this.margin_top = 12;
        get_style_context().add_class("geary-media-embed");

        bool is_video = (link.kind == MediaLinks.Kind.VIDEO);

        // Title line: kind of content and "open in browser"
        var header = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 6);
        var icon = new Gtk.Image.from_icon_name(
            is_video ? "video-x-generic-symbolic" : "mark-location-symbolic",
            Gtk.IconSize.BUTTON
        );
        header.pack_start(icon, false, false, 0);
        var title = new Gtk.Label(
            is_video
            // Translators: Title above a video embedded in an email
            ? _("YouTube video")
            // Translators: Title above a map embedded in an email
            : _("Google Maps map")
        );
        title.get_style_context().add_class("dim-label");
        header.pack_start(title, false, false, 0);
        var open = new Gtk.LinkButton.with_label(
            link.original,
            // Translators: Link opening an embedded video or map in
            // the web browser
            _("Open in browser")
        );
        open.halign = Gtk.Align.END;
        header.pack_end(open, false, false, 0);
        pack_start(header, false, false, 0);

        this.content.hexpand = true;
        pack_start(this.content, false, false, 0);

        if (load_now) {
            start_loading();
        } else {
            show_placeholder(is_video);
        }
        show_all();
    }

    private void show_placeholder(bool is_video) {
        var button = new Gtk.Button.with_label(
            is_video
            // Translators: Button loading a video embedded in an email
            ? _("Show the video")
            // Translators: Button loading a map embedded in an email
            : _("Show the map")
        );
        button.halign = Gtk.Align.START;
        button.tooltip_text = is_video
            // Translators: Tooltip of the button loading an embedded video
            ? _("Contacts YouTube")
            // Translators: Tooltip of the button loading an embedded map
            : _("Contacts Google Maps");
        button.clicked.connect(() => {
            button.destroy();
            start_loading();
        });
        this.content.pack_start(button, false, false, 0);
        button.show();
    }

    private void start_loading() {
        if (this.link.embed != null) {
            create_view(this.link.embed);
        } else {
            resolve_short_link.begin();
        }
    }

    /** Follows a maps.app.goo.gl link to the full Google Maps one. */
    private async void resolve_short_link() {
        string address = this.link.original;
        var session = new Soup.Session();
        session.timeout = 10;
        try {
            for (int hop = 0; hop < 5; hop++) {
                var message = new Soup.Message("GET", address);
                message.flags |= Soup.MessageFlags.NO_REDIRECT;
                yield session.send_and_read_async(
                    message, GLib.Priority.DEFAULT, null
                );
                string? location = message.response_headers.get_one("Location");
                if (location == null) {
                    break;
                }
                address = GLib.Uri.resolve_relative(
                    address, location, GLib.UriFlags.NONE
                );
                MediaLinks.Link? resolved = MediaLinks.classify(address);
                if (resolved != null && resolved.embed != null) {
                    this.link.embed = resolved.embed;
                    create_view(resolved.embed);
                    return;
                }
            }
        } catch (GLib.Error err) {
            debug("Could not resolve %s: %s", this.link.original, err.message);
        }
        // Translators: Shown when a short map link can't be displayed
        var label = new Gtk.Label(_("This map can't be shown here."));
        label.halign = Gtk.Align.START;
        label.get_style_context().add_class("dim-label");
        this.content.pack_start(label, false, false, 0);
        label.show();
    }

    private void create_view(string embed) {
        var settings = new WebKit.Settings();
        settings.enable_javascript = true;
        settings.enable_fullscreen = true;
        settings.enable_developer_extras = false;
        settings.enable_html5_local_storage = false;
        settings.enable_html5_database = false;
        settings.javascript_can_open_windows_automatically = false;
        settings.media_playback_requires_user_gesture = true;
        settings.hardware_acceleration_policy =
            WebKit.HardwareAccelerationPolicy.NEVER;

        this.view = (WebKit.WebView) GLib.Object.new(
            typeof(WebKit.WebView),
            "web-context", get_context(),
            "settings", settings
        );
        this.view.hexpand = true;
        this.view.decide_policy.connect(on_decide_policy);
        this.view.scroll_event.connect(on_scroll_event);
        this.view.context_menu.connect(() => { return true; });

        bool is_video = (this.link.kind == MediaLinks.Kind.VIDEO);
        string allow = is_video
            ? "autoplay; encrypted-media; picture-in-picture; fullscreen"
            : "fullscreen";
        string html = """<!DOCTYPE html>
<html><head><meta name="referrer" content="strict-origin-when-cross-origin">
<style>html,body{margin:0;height:100%%;overflow:hidden;background:%s}
iframe{border:0;width:100%%;height:100%%;display:block}</style></head>
<body><iframe src="%s" allow="%s" allowfullscreen
referrerpolicy="strict-origin-when-cross-origin"></iframe></body></html>""".printf(
            is_video ? "#000" : "transparent",
            GLib.Markup.escape_text(embed),
            allow
        );
        if (is_video) {
            // WebKit sends no referrer for the frame of a page loaded
            // from a string, so the player is loaded directly, with
            // the referrer YouTube requires
            var request = new WebKit.URIRequest(embed);
            request.get_http_headers().append("Referer", BASE_URI);
            this.view.load_request(request);
        } else {
            this.view.load_html(html, BASE_URI);
        }

        var frame = new Gtk.Frame(null);
        frame.add(this.view);
        frame.hexpand = true;
        if (is_video) {
            // The width comes from the space available, up to
            // MAX_VIDEO_WIDTH; the height follows, in 16:9. The view
            // asks for no width, so its size never feeds back into
            // the width it is given.
            this.current_height = MAX_VIDEO_WIDTH * 9 / 16;
            this.view.height_request = this.current_height;
            frame.size_allocate.connect(on_video_allocated);
            var clamp = new Hdy.Clamp();
            clamp.maximum_size = MAX_VIDEO_WIDTH;
            clamp.tightening_threshold = MAX_VIDEO_WIDTH;
            clamp.halign = Gtk.Align.FILL;
            clamp.add(frame);
            this.content.pack_start(clamp, false, false, 0);
            clamp.show_all();
        } else {
            this.view.height_request = MAP_HEIGHT;
            this.content.pack_start(frame, false, false, 0);
            frame.show_all();
        }
    }

    private void on_video_allocated(Gtk.Widget frame, Gtk.Allocation allocation) {
        // Ignore the first, empty allocations
        if (allocation.width < 160) {
            return;
        }
        int height = allocation.width * 9 / 16;
        if ((height - this.current_height).abs() > 2) {
            this.current_height = height;
            // Resize outside of the allocation pass
            GLib.Idle.add(() => {
                if (this.view != null) {
                    this.view.height_request = this.current_height;
                }
                return GLib.Source.REMOVE;
            });
        }
    }

    private bool on_decide_policy(WebKit.PolicyDecision decision,
                                  WebKit.PolicyDecisionType type) {
        if (type == WebKit.PolicyDecisionType.NAVIGATION_ACTION ||
            type == WebKit.PolicyDecisionType.NEW_WINDOW_ACTION) {
            var navigation = (WebKit.NavigationPolicyDecision) decision;
            WebKit.NavigationAction action = navigation.get_navigation_action();
            string? target = action.get_request().get_uri();
            string? frame = action.get_frame_name();
            bool top_level = (frame == null || frame == "");
            // The player itself loads in its frame; a click that
            // would replace this view or open a window goes to the
            // web browser instead
            if (type == WebKit.PolicyDecisionType.NEW_WINDOW_ACTION ||
                (top_level &&
                 action.get_navigation_type() == WebKit.NavigationType.LINK_CLICKED)) {
                if (target != null && target.has_prefix("http")) {
                    try {
                        Gtk.show_uri_on_window(
                            get_toplevel() as Gtk.Window,
                            target,
                            Gtk.get_current_event_time()
                        );
                    } catch (GLib.Error err) {
                        debug("Could not open %s: %s", target, err.message);
                    }
                }
                decision.ignore();
                return true;
            }
        }
        return false;
    }

    /** Passes plain scrolling to the conversation. */
    private bool on_scroll_event(Gdk.EventScroll event) {
        if ((event.state & Gdk.ModifierType.CONTROL_MASK) != 0) {
            return false;
        }
        var scrolled = get_ancestor(typeof(Gtk.ScrolledWindow)) as Gtk.ScrolledWindow;
        if (scrolled == null) {
            return true;
        }
        // Move the conversation directly: forwarding a copy of the
        // event to another window breaks its reference count
        Gtk.Adjustment adjustment = scrolled.get_vadjustment();
        double step = GLib.Math.pow(adjustment.page_size, 2.0 / 3.0);
        double delta = 0.0;
        switch (event.direction) {
        case Gdk.ScrollDirection.UP:
            delta = -step;
            break;
        case Gdk.ScrollDirection.DOWN:
            delta = step;
            break;
        case Gdk.ScrollDirection.SMOOTH:
            delta = event.delta_y * step;
            break;
        default:
            return true;
        }
        adjustment.value = (adjustment.value + delta).clamp(
            adjustment.lower, adjustment.upper - adjustment.page_size
        );
        return true;
    }
}
