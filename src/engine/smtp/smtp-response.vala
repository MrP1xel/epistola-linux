/* Copyright 2016 Software Freedom Conservancy Inc.
 *
 * This software is licensed under the GNU Lesser General Public License
 * (version 2.1 or later).  See the COPYING file in this distribution.
 */

public class Geary.Smtp.Response {
    public ResponseCode code { get; private set; }
    public ResponseLine first_line { get; private set; }
    public Gee.List<ResponseLine> lines { get; private set; }

    public Response(Gee.List<ResponseLine> lines) {
        assert(lines.size > 0);

        code = lines[0].code;
        first_line = lines[0];
        this.lines = lines.read_only_view;
    }

    /**
     * Local patch (geary-customized): throws an error for a response
     * to one of the steps of sending a message.
     *
     * A permanent failure is about the message itself, unless its
     * code is about the session or authentication.
     */
    [NoReturn]
    public void throw_message_error(string msg) throws SmtpError {
        if (this.code.get_status() == PERMANENT_FAILURE) {
            switch (this.code.to_string()) {
            case "500": // Unknown command
            case "502": // Command not implemented
            case "503": // Bad sequence of commands
            case "530": // Authentication required
            case "534": // Authentication mechanism too weak
            case "535": // Authentication failed
            case "538": // Encryption required
                break;

            default:
                throw new SmtpError.MESSAGE_REJECTED(
                    "%s %s", this.code.to_string(), get_explanation()
                );
            }
        }
        throw_error(msg);
    }

    /** The text of all lines, on a single one. */
    public string get_explanation() {
        var text = new StringBuilder();
        foreach (ResponseLine line in this.lines) {
            if (!Geary.String.is_empty_or_whitespace(line.explanation)) {
                if (text.len > 0) {
                    text.append_c(' ');
                }
                text.append(line.explanation.strip());
            }
        }
        return text.str;
    }

    [NoReturn]
    public void throw_error(string msg) throws SmtpError {
        throw new SmtpError.SERVER_ERROR("%s: %s", msg, first_line.to_string());
    }

    public string to_string() {
        StringBuilder builder = new StringBuilder();

        foreach (ResponseLine line in lines) {
            builder.append(line.to_string());
            builder.append("\n");
        }

        return builder.str;
    }
}

