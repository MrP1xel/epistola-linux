/* Copyright 2016 Software Freedom Conservancy Inc.
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later).  See the COPYING file in this distribution.
 */

/**
 * Draws the count badge and calculates its dimensions.
 */
public class CountBadge : Geary.BaseObject {
    public const string UNREAD_BG_COLOR = "#888888";
	public const int SPACING = 6;

    private const int FONT_SIZE_MESSAGE_COUNT = 8;
    private const int PADDING_X = 7;
    private const int PADDING_Y = 2;

    public int count { get; set; default = 0; }

    private int min = 0;

    /**
     * Creates a count badge.
     * @param min Minimum count to draw.
     */
    public CountBadge(int min) {
        this.min = min;
    }

    public int get_width(Gtk.Widget widget) {
        int width = 0;
        render_internal(widget, null, 0, 0, false, out width, null);

        return width;
    }

    public int get_height(Gtk.Widget widget) {
        int height = 0;
        render_internal(widget, null, 0, 0, false, null, out height);

        return height;
    }

    public void render(Gtk.Widget widget, Cairo.Context? ctx, int x, int y, bool selected) {
        render_internal(widget, ctx, x, y, selected, null, null);
    }

    private void render_internal(Gtk.Widget widget, Cairo.Context? ctx, int x, int y, bool selected,
        out int? width, out int? height) {
        if (count < min) {
            width = 0;
            height = 0;

            return;
        }

        // Local patch (geary-customized): a rounder, coloured bubble
        var style = widget.get_style_context();
        Gdk.RGBA accent;
        if (!style.lookup_color("theme_selected_bg_color", out accent)) {
            accent = { 0.2, 0.5, 0.9, 1.0 };
        }
        // On the selected row the colours are swapped, to stay visible
        Gdk.RGBA fill = accent;
        if (selected) {
            fill = { 1.0, 1.0, 1.0, 1.0 };
        }
        Gdk.RGBA text = { 1.0, 1.0, 1.0, 1.0 };
        if (selected) {
            text = accent;
        }
        string mails =
            "<span foreground='#%02x%02x%02x' font='%d' weight='bold'>%d</span>"
            .printf((uint) (text.red * 255), (uint) (text.green * 255),
                    (uint) (text.blue * 255), FONT_SIZE_MESSAGE_COUNT, count);

        Pango.Layout layout_num = widget.create_pango_layout(null);
        layout_num.set_markup(mails, -1);
        layout_num.set_alignment(Pango.Alignment.RIGHT);

        Pango.Rectangle? ink_rect;
        Pango.Rectangle? logical_rect;
        layout_num.get_pixel_extents(out ink_rect, out logical_rect);
        if (ctx != null) {
            double bg_height = logical_rect.height + PADDING_Y * 2;
            double bg_width = double.max(
                logical_rect.width + PADDING_X * 2, bg_height
            );
            double radius = bg_height / 2.0;
            double degrees = Math.PI / 180.0;

            // Create rounded rect.
            ctx.new_sub_path();
            ctx.arc(x + bg_width - radius,  y + radius, radius, -90 * degrees, 0 * degrees);
            ctx.arc(x + bg_width - radius,  y + bg_height - radius, radius, 0 * degrees, 90 * degrees);
            ctx.arc(x + radius, y + bg_height - radius, radius, 90 * degrees, 180 * degrees);
            ctx.arc(x + radius, y + radius, radius, 180 * degrees, 270 * degrees);
            ctx.close_path();

            // Colorize our shape.
            Gdk.cairo_set_source_rgba(ctx, fill);
            ctx.fill_preserve();
            // A soft light from above gives it some volume
            var shine = new Cairo.Pattern.linear(0, y, 0, y + bg_height);
            shine.add_color_stop_rgba(0.0, 1, 1, 1, 0.35);
            shine.add_color_stop_rgba(0.55, 1, 1, 1, 0.0);
            ctx.set_source(shine);
            ctx.fill();

            // Center the text.
            ctx.move_to(x + (bg_width / 2) - logical_rect.width / 2,
                        y + PADDING_Y);
            Pango.cairo_show_layout(ctx, layout_num);
        }

        height = logical_rect.height + PADDING_Y * 2;
        width = int.max(logical_rect.width + PADDING_X * 2, height);
    }
}
