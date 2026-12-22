/*
 * Copyright 2026 geary-customized contributors
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

/**
 * Local patch (geary-customized): finds YouTube videos and Google
 * Maps places linked from an email, and builds the address of their
 * embeddable player or map.
 */
namespace Components.MediaLinks {

    public enum Kind { VIDEO, MAP }

    /** A video or map found in an email. */
    public class Link : GLib.Object {
        public Kind kind { get; construct; }
        /** The link as written in the email. */
        public string original { get; construct; }
        /** The address of the player or map, or null when the link
         * must first be resolved (short Google Maps links). */
        public string? embed { get; set; }

        public Link(Kind kind, string original, string? embed) {
            Object(kind: kind, original: original, embed: embed);
        }
    }

    private const string YOUTUBE_EMBED =
        "https://www.youtube-nocookie.com/embed/%s?rel=0%s";
    private const string MAPS_EMBED =
        "https://maps.google.com/maps?q=%s%s&output=embed";

    /**
     * Returns the videos and maps linked from a text or HTML body, in
     * order, without duplicates, at most `max` of them.
     */
    public Gee.List<Link> find(string body, int max) {
        var found = new Gee.ArrayList<Link>();
        var seen = new Gee.HashSet<string>();
        try {
            var url = new GLib.Regex(
                "https?://[^\\s\"'<>()\\[\\]]+",
                GLib.RegexCompileFlags.CASELESS
            );
            GLib.MatchInfo info;
            url.match(body, 0, out info);
            while (info.matches() && found.size < max) {
                string raw = info.fetch(0)
                    .replace("&amp;", "&")
                    .replace("&#38;", "&");
                // Trailing punctuation of the sentence
                while (raw.length > 0 && ".,;:!?".index_of_char(raw[raw.length - 1]) >= 0) {
                    raw = raw.substring(0, raw.length - 1);
                }
                Link? link = classify(raw);
                if (link != null) {
                    string key = link.embed ?? link.original;
                    if (!seen.contains(key)) {
                        seen.add(key);
                        found.add(link);
                    }
                }
                info.next();
            }
        } catch (GLib.RegexError err) {
            debug("Media link regex: %s", err.message);
        }
        return found;
    }

    /** Returns the video or map of a link, or null for other links. */
    public Link? classify(string address) {
        GLib.Uri uri;
        try {
            uri = GLib.Uri.parse(address, GLib.UriFlags.NONE);
        } catch (GLib.Error err) {
            return null;
        }
        string? host = uri.get_host();
        if (host == null) {
            return null;
        }
        host = host.down();
        if (host.has_prefix("www.")) {
            host = host.substring(4);
        }
        string path = uri.get_path() ?? "";
        GLib.HashTable<string,string> query = parse_query(uri.get_query());

        // YouTube
        string? video = null;
        if (host == "youtu.be") {
            video = path.length > 1 ? path.substring(1) : null;
        } else if (host == "youtube.com" || host == "m.youtube.com" ||
                   host == "music.youtube.com" ||
                   host == "youtube-nocookie.com") {
            if (path == "/watch") {
                video = query.get("v");
            } else {
                foreach (string prefix in new string[] {
                        "/shorts/", "/embed/", "/live/", "/v/" }) {
                    if (path.has_prefix(prefix)) {
                        video = path.substring(prefix.length);
                    }
                }
            }
        }
        if (video != null) {
            if (video.index_of_char('/') >= 0) {
                video = video.substring(0, video.index_of_char('/'));
            }
            if (!is_video_id(video)) {
                return null;
            }
            int start = parse_time(query.get("t") ?? query.get("start"));
            return new Link(
                Kind.VIDEO, address,
                YOUTUBE_EMBED.printf(
                    video, start > 0 ? "&start=%d".printf(start) : ""
                )
            );
        }

        // Google Maps short links: resolved later
        if (host == "maps.app.goo.gl" ||
            (host == "goo.gl" && path.has_prefix("/maps"))) {
            return new Link(Kind.MAP, address, null);
        }

        // Google Maps
        bool is_maps = host.has_prefix("maps.google.") ||
            ((host.has_prefix("google.") || host == "google.com") &&
             path.has_prefix("/maps"));
        if (!is_maps) {
            return null;
        }
        string? place = query.get("q") ?? query.get("query");
        string? zoom = null;
        string[] steps = path.split("/");
        for (int i = 0; i < steps.length; i++) {
            string step = GLib.Uri.unescape_string(steps[i]) ?? steps[i];
            if ((step == "place" || step == "search") && i + 1 < steps.length) {
                place = (GLib.Uri.unescape_string(steps[i + 1]) ?? steps[i + 1])
                    .replace("+", " ");
            } else if (step == "dir") {
                // Directions can't be embedded without an API key
                return null;
            } else if (step.has_prefix("@")) {
                string[] parts = step.substring(1).split(",");
                if (parts.length >= 2 && place == null) {
                    place = parts[0] + "," + parts[1];
                }
                if (parts.length >= 3 && parts[2].has_suffix("z")) {
                    zoom = parts[2].substring(0, parts[2].length - 1);
                }
            }
        }
        if (place == null || place.strip() == "") {
            return null;
        }
        string zoom_param = "";
        if (zoom != null) {
            zoom_param = "&z=%d".printf((int) double.parse(zoom));
        }
        return new Link(
            Kind.MAP, address,
            MAPS_EMBED.printf(
                GLib.Uri.escape_string(place.strip(), null, false), zoom_param
            )
        );
    }

    private bool is_video_id(string id) {
        if (id.length != 11) {
            return false;
        }
        for (int i = 0; i < id.length; i++) {
            char c = id[i];
            if (!(c.isalnum() || c == '-' || c == '_')) {
                return false;
            }
        }
        return true;
    }

    /** Parses "90", "90s" or "1m30s" into seconds. */
    private int parse_time(string? value) {
        if (value == null) {
            return 0;
        }
        int total = 0;
        int number = 0;
        bool any = false;
        for (int i = 0; i < value.length; i++) {
            char c = value[i];
            if (c.isdigit()) {
                number = number * 10 + (c - '0');
                any = true;
            } else if (c == 'h') {
                total += number * 3600; number = 0;
            } else if (c == 'm') {
                total += number * 60; number = 0;
            } else if (c == 's') {
                total += number; number = 0;
            } else {
                return 0;
            }
        }
        return any ? total + number : 0;
    }

    private GLib.HashTable<string,string> parse_query(string? query) {
        var table = new GLib.HashTable<string,string>(str_hash, str_equal);
        if (query != null) {
            foreach (string pair in query.split("&")) {
                int eq = pair.index_of_char('=');
                if (eq > 0) {
                    string val = pair.substring(eq + 1).replace("+", " ");
                    table.insert(
                        pair.substring(0, eq),
                        GLib.Uri.unescape_string(val) ?? val
                    );
                }
            }
        }
        return table;
    }
}
