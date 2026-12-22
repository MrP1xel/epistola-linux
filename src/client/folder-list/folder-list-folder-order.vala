/*
 * Local patch (geary-customized): order of the folders in the folder
 * list, as chosen by drag and drop.
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later).  See the COPYING file in this distribution.
 */

namespace FolderList.FolderOrder {

    private const string KEY = "folder-order";

    private GLib.Settings? settings = null;
    private Gee.Map<string,int>? positions = null;

    private void ensure_loaded() {
        if (positions == null) {
            positions = new Gee.HashMap<string,int>();
            settings = new GLib.Settings("org.gnome.Geary");
            int i = 0;
            foreach (string key in settings.get_strv(KEY)) {
                positions.set(key, i++);
            }
        }
    }

    /** The key identifying a folder of an account across restarts. */
    public string key_for(Geary.Folder folder) {
        return folder.account.information.id + "\n" + folder.path.to_string();
    }

    /**
     * Compares two folders by their chosen order: folders with a
     * chosen position come first, in that order. Returns 0 when
     * neither has one, so the usual order applies.
     */
    public int compare(Sidebar.Entry a, Sidebar.Entry b) {
        var entry_a = a as FolderEntry;
        var entry_b = b as FolderEntry;
        if (entry_a == null || entry_b == null) {
            return 0;
        }
        ensure_loaded();
        string key_a = key_for(entry_a.folder);
        string key_b = key_for(entry_b.folder);
        bool has_a = positions.has_key(key_a);
        bool has_b = positions.has_key(key_b);
        if (has_a && has_b) {
            return positions.get(key_a) - positions.get(key_b);
        }
        if (has_a) {
            return -1;
        }
        if (has_b) {
            return 1;
        }
        return 0;
    }

    /**
     * Records the given folders, already in their new order, as one
     * block of the saved order, replacing their former positions.
     */
    public void set_order(Gee.List<Geary.Folder> folders) {
        ensure_loaded();
        var keys = new Gee.ArrayList<string>();
        foreach (var folder in folders) {
            keys.add(key_for(folder));
        }

        // Keep every other saved key, in its order, then this block
        var all = new Gee.ArrayList<string>();
        foreach (string key in settings.get_strv(KEY)) {
            if (!keys.contains(key)) {
                all.add(key);
            }
        }
        all.add_all(keys);

        positions.clear();
        int i = 0;
        foreach (string key in all) {
            positions.set(key, i++);
        }
        // Not all.to_array(): that array is not null-terminated, which
        // set_strv() requires, and passing it crashed the app
        string[] saved = {};
        foreach (string key in all) {
            saved += key;
        }
        settings.set_strv(KEY, saved);
    }

    private const string ACCOUNT_KEY = "account-order";

    /**
     * Position of an account's block in the folder list: the order
     * chosen by drag and drop, else the account's usual order.
     * Kept apart from the account's ordinal, so that its colour does
     * not change when its block is moved.
     */
    public int account_position(Geary.AccountInformation account) {
        ensure_loaded();
        string[] order = settings.get_strv(ACCOUNT_KEY);
        for (int i = 0; i < order.length; i++) {
            if (order[i] == account.id) {
                return i;
            }
        }
        return order.length + account.ordinal;
    }

    /** Records the order of the account blocks. */
    public void set_account_order(string[] ids) {
        ensure_loaded();
        settings.set_strv(ACCOUNT_KEY, ids);
    }
}
