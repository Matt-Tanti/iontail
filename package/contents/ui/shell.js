.pragma library

// Makes text safe to pass to /bin/sh as one word.
function quote(text) {
    return "'" + text.replace(/'/g, "'\\''") + "'";
}
