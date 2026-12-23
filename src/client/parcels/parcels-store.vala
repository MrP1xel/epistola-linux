/*
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later).  See the COPYING file in this distribution.
 */

/**
 * The parcels of every account, kept up to date as email arrives.
 *
 * Each account gets a search folder for the email of the known shops
 * and carriers. Only their subject is read at first; the body is then
 * read, from the local database, for those about a parcel.
 */
public class Parcels.Store : GLib.Object {


    /** Older email is ignored: its parcel arrived long ago. */
    private const int MAX_AGE_DAYS = 120;

    /** Wait for other changes before reading email again. */
    private const uint UPDATE_DELAY_MSEC = 250;


    private class AccountParcels {

        public Geary.App.SearchFolder folder;
        public ulong[] handlers = {};
        public GLib.Cancellable cancellable = new GLib.Cancellable();
        public bool is_updating = false;
        public bool needs_update = false;
        public uint delay = 0;

        // Email already read, null for those not about a parcel
        public Gee.Map<Geary.EmailIdentifier,Parcel.Entry?> known =
            new Gee.HashMap<Geary.EmailIdentifier,Parcel.Entry?>();
        public Gee.List<Parcel> parcels = new Gee.ArrayList<Parcel>();
        public Gee.Map<Geary.EmailIdentifier,Parcel> by_email =
            new Gee.HashMap<Geary.EmailIdentifier,Parcel>();

    }


    /** Fired when any parcel was added, removed or updated. */
    public signal void changed();


    private Gee.Map<Geary.Account,AccountParcels> accounts =
        new Gee.HashMap<Geary.Account,AccountParcels>();


    /** Starts following the parcels of an account. */
    public void add_account(Geary.Account account) {
        if (this.accounts.has_key(account)) {
            return;
        }
        Geary.App.SearchFolder? folder = new_folder(account);
        if (folder == null) {
            return;
        }
        var state = new AccountParcels();
        state.folder = folder;
        state.handlers += folder.email_inserted.connect(() => {
            queue_update(account);
        });
        state.handlers += folder.email_removed.connect(() => {
            queue_update(account);
        });
        this.accounts.set(account, state);
    }

    /** Forgets the parcels of an account. */
    public void remove_account(Geary.Account account) {
        AccountParcels? state = null;
        if (this.accounts.unset(account, out state)) {
            state.cancellable.cancel();
            foreach (ulong handler in state.handlers) {
                state.folder.disconnect(handler);
            }
            if (state.delay != 0) {
                GLib.Source.remove(state.delay);
                state.delay = 0;
            }
            changed();
        }
    }

    /** Forgets every account. */
    public void clear() {
        foreach (var account in this.accounts.keys.to_array()) {
            remove_account(account);
        }
    }

    /**
     * A new folder with the email parcels are made from, one for each
     * account, to show their conversations.
     */
    public Gee.List<Geary.Folder> new_folders() {
        var folders = new Gee.ArrayList<Geary.Folder>();
        foreach (var account in this.accounts.keys) {
            Geary.App.SearchFolder? folder = new_folder(account);
            if (folder != null) {
                folders.add(folder);
            }
        }
        return folders;
    }

    /** Parcels on their way, next delivery first. */
    public Gee.List<Parcel> get_active(GLib.DateTime now) {
        var active = new Gee.ArrayList<Parcel>();
        foreach (var state in this.accounts.values) {
            foreach (var parcel in state.parcels) {
                if (parcel.is_active(now)) {
                    active.add(parcel);
                }
            }
        }
        active.sort(Parcel.compare_active);
        return active;
    }

    /** Parcels no longer on their way, the most recent first. */
    public Gee.List<Parcel> get_history(GLib.DateTime now) {
        var history = new Gee.ArrayList<Parcel>();
        foreach (var state in this.accounts.values) {
            foreach (var parcel in state.parcels) {
                if (!parcel.is_active(now)) {
                    history.add(parcel);
                }
            }
        }
        history.sort(Parcel.compare_updated);
        return history;
    }

    /** The parcel the last email of a conversation is about, if any. */
    public Parcel? get_for_conversation(Geary.App.Conversation conversation) {
        AccountParcels? state = this.accounts.get(
            conversation.base_folder.account
        );
        Geary.Email? email = conversation.get_latest_recv_email(ANYWHERE);
        return (state != null && email != null)
            ? state.by_email.get(email.id) : null;
    }

    private Geary.App.SearchFolder? new_folder(Geary.Account account) {
        var expression = new Gee.ArrayList<Geary.SearchQuery.Term>();
        expression.add(
            new Geary.SearchQuery.EmailTextTerm.disjunction(
                FROM, EXACT, Notice.get_search_terms()
            )
        );
        try {
            var folder = new Geary.App.SearchFolder(
                account, account.local_folder_root
            );
            folder.show_matches = false;
            folder.update_query(
                account.new_search_query(expression, "parcels")
            );
            return folder;
        } catch (GLib.Error err) {
            warning("Could not search for parcels: %s", err.message);
            return null;
        }
    }

    private void queue_update(Geary.Account account) {
        AccountParcels? state = this.accounts.get(account);
        if (state != null && state.delay == 0) {
            state.delay = GLib.Timeout.add(UPDATE_DELAY_MSEC, () => {
                state.delay = 0;
                update.begin(account, state);
                return GLib.Source.REMOVE;
            });
        }
    }

    private async void update(Geary.Account account, AccountParcels state) {
        if (state.is_updating) {
            state.needs_update = true;
            return;
        }
        state.is_updating = true;
        do {
            state.needs_update = false;
            try {
                yield read_email(account, state);
            } catch (GLib.IOError.CANCELLED err) {
                // The account was removed
            } catch (GLib.Error err) {
                warning("Could not update parcels: %s", err.message);
            }
        } while (state.needs_update && !state.cancellable.is_cancelled());
        state.is_updating = false;
    }

    private async void read_email(Geary.Account account, AccountParcels state)
        throws GLib.Error {
        Gee.List<Geary.Email>? found = yield state.folder.list_email_by_id_async(
            null,
            Geary.App.SearchFolder.MAX_RESULT_EMAILS,
            ENVELOPE | PROPERTIES,
            NONE,
            state.cancellable
        );

        var oldest = new GLib.DateTime.now_local().add_days(-MAX_AGE_DAYS);
        var current = new Gee.HashMap<Geary.EmailIdentifier,Parcel.Entry?>();
        if (found != null) {
            foreach (var email in found) {
                if (email.properties.date_received.compare(oldest) < 0) {
                    continue;
                }
                current.set(
                    email.id,
                    state.known.has_key(email.id)
                        ? state.known.get(email.id)
                        : yield read_entry(account, email, state.cancellable)
                );
            }
        }
        state.cancellable.set_error_if_cancelled();
        state.known = current;

        var entries = new Gee.ArrayList<Parcel.Entry>();
        foreach (var entry in current.values) {
            if (entry != null) {
                entries.add(entry);
            }
        }
        state.parcels = Parcel.group(account, entries);
        state.by_email = new Gee.HashMap<Geary.EmailIdentifier,Parcel>();
        foreach (var parcel in state.parcels) {
            foreach (var entry in parcel.entries) {
                state.by_email.set(entry.id, parcel);
            }
        }
        changed();
    }

    private async Parcel.Entry? read_entry(Geary.Account account,
                                           Geary.Email email,
                                           GLib.Cancellable cancellable)
        throws GLib.IOError.CANCELLED {
        Geary.RFC822.MailboxAddress? sender = Util.Email.get_primary_originator(email);
        if (sender == null || email.subject == null) {
            return null;
        }
        Notice? notice = Notice.recognise(
            sender.address, email.subject.value, email.properties.date_received
        );
        if (notice == null) {
            return null;
        }
        try {
            Geary.Email full = yield account.local_fetch_email_async(
                email.id, Geary.Email.REQUIRED_FOR_MESSAGE, cancellable
            );
            notice.read_body(get_text(full.get_message()));
        } catch (GLib.IOError.CANCELLED err) {
            throw err;
        } catch (GLib.Error err) {
            // The subject is enough to know the status
            debug("Could not read the body of a parcel email: %s", err.message);
        }
        return new Parcel.Entry(notice, email.id);
    }

    /** All the text of an email: its two versions can differ. */
    private string get_text(Geary.RFC822.Message message) throws GLib.Error {
        var text = new GLib.StringBuilder();
        if (message.has_plain_body()) {
            text.append(message.get_plain_body(false, null) ?? "");
            text.append_c('\n');
        }
        if (message.has_html_body()) {
            text.append(
                Geary.HTML.html_to_text(message.get_html_body(null) ?? "")
            );
        }
        return text.str;
    }

}
