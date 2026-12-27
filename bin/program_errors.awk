# Synopsis:
# Turn the errors in a compiler's output or a program's error output into
# error_raised and error_frame_added events, one per line on the output.

# Usage:
# awk -v mode=compile -f bin/program_errors.awk compiler-output
#   One event for each error the compiler printed, such as
#   Main.kt:5:5: error: unresolved reference 'jump'.
# awk -v mode=runtime -v entry=Main.kt -v class=MainKt -f bin/program_errors.awk error-output
#   The exception that nothing caught, then the places in the entry file that were running.
#   CLASS is the class of the entry file's functions, which is left out of their names.

# Awks differ in how gsub reads a backslash in the replacement, so this builds the result one character at a time.
function escape(field,    out, i, c) {
    out = ""
    for (i = 1; i <= length(field); i++) {
        c = substr(field, i, 1)
        if (c == "\\") out = out "\\\\"
        else if (c == "\t") out = out "\\t"
        else if (c == "\r") out = out "\\r"
        else if (c == "\n") out = out "\\n"
        else out = out c
    }
    return out
}

function basename(path) {
    sub(/.*\//, "", path)
    return path
}

function finish_error() {
    if (errors == 0) return
    raws[errors] = raw
}

mode == "compile" && /^[^ ]+\.kt:[0-9]+:[0-9]+: error: / {
    finish_error()
    errors++
    split($0, parts, ":")
    files[errors] = basename(parts[1])
    lines[errors] = parts[2]
    columns[errors] = parts[3]
    messages[errors] = substr($0, index($0, ": error: ") + 9)
    raw = $0
    closed = 0
    output = output (output == "" ? "" : "\n") $0
    next
}

mode == "compile" {
    if (errors > 0 && !/^[0-9]+ errors?$/ && !/^[0-9]+ warnings?$/ && !/: warning: /) {
        raw = raw "\n" $0
        if (columns[errors] == "" && /^ *\^/) {
            match($0, /\^/)
            columns[errors] = RSTART
        }
    } else if (errors > 0) {
        finish_error()
        raw = ""
        closed = 1
    }
    output = output (output == "" ? "" : "\n") $0
    next
}

mode == "runtime" && /^Exception in thread "main" / {
    exception = substr($0, length("Exception in thread \"main\" ") + 1)
    raw = $0
    in_exception = 1
    in_frames = 0
    frames = 0
    next
}

mode == "runtime" && in_exception && /^\tat / {
    in_frames = 1
    raw = raw "\n" $0
    if (match($0, /\([^()]*:[0-9]+\)$/)) {
        place = substr($0, RSTART + 1, RLENGTH - 2)
        line = place
        sub(/.*:/, "", line)
        sub(/:[0-9]+$/, "", place)
        if (place == entry) {
            name = $0
            sub(/^\tat /, "", name)
            sub(/\(.*/, "", name)
            if (index(name, class ".") == 1) name = substr(name, length(class) + 2)
            frames++
            frame_lines[frames] = line
            frame_names[frames] = name
        }
    }
    next
}

mode == "runtime" && in_exception && !in_frames {
    exception = exception "\n" $0
    raw = raw "\n" $0
    next
}

mode == "runtime" && in_exception && in_frames {
    # The frames end at the first line that is not one, such as "Caused by:".
    in_exception = 0
}

END {
    if (mode == "compile") {
        if (!closed) finish_error()
        for (i = 1; i <= errors; i++) {
            event = "@error_raised\tcompile\t" lines[i] "\t\t" escape(messages[i]) "\tfile\t" escape(files[i])
            if (columns[i] != "") event = event "\tstart_column\t" columns[i]
            print event "\traw\t" escape(raws[i])
        }
        if (errors == 0 && output != "") print "@error_raised\tcompile\t\t\t" escape(output)
    }
    if (mode == "runtime" && exception != "") {
        # The first line is the type, then a colon and the message.
        type = exception
        sub(/:.*/, "", type)
        message = substr(exception, length(type) + 1)
        sub(/^: /, "", message)
        line = frames > 0 ? frame_lines[1] : ""
        event = "@error_raised\truntime\t" line "\t" escape(type) "\t" escape(message)
        if (frames > 0) event = event "\tfile\t" entry
        print event "\traw\t" escape(raw)
        for (i = 1; i <= frames; i++) {
            print "@error_frame_added\t" frame_lines[i] "\t" entry "\t" escape(frame_names[i])
        }
    }
}
