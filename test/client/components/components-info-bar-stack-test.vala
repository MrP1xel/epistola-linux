/*
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later). See the COPYING file in this distribution.
 */

public class Components.InfoBarStackTest : TestCase {


    public InfoBarStackTest() {
        base("Components.InfoBarStackTest");
        add_test("hidden_bar_is_removed", hidden_bar_is_removed);
        add_test("replaced_bar_shows_next", replaced_bar_shows_next);
        add_test("removed_bar_can_be_shown_again", removed_bar_can_be_shown_again);
    }

    public void hidden_bar_is_removed() throws GLib.Error {
        var stack = new InfoBarStack(SINGLE);
        var first = new InfoBar("first");
        stack.add(first);
        assert_true(stack.has_current);
        assert_true(stack.visible);

        first.revealed = false;
        assert_false(stack.has_current);
        assert_false(stack.visible);

        var second = new InfoBar("second");
        stack.add(second);
        assert_true(stack.current_info_bar == second);
        assert_true(second.revealed);
    }

    public void replaced_bar_shows_next() throws GLib.Error {
        var stack = new InfoBarStack(SINGLE);
        var first = new InfoBar("first");
        var second = new InfoBar("second");
        stack.add(first);
        stack.add(second);
        assert_true(stack.current_info_bar == second);
        assert_true(second.revealed);
        assert_false(first.revealed);
    }

    public void removed_bar_can_be_shown_again() throws GLib.Error {
        var stack = new InfoBarStack(SINGLE);
        var bar = new InfoBar("bar");
        stack.add(bar);
        stack.remove(bar);
        assert_false(stack.has_current);
        assert_false(stack.visible);

        stack.add(bar);
        assert_true(stack.current_info_bar == bar);
        assert_true(bar.revealed);
    }

}
