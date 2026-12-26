# Translate the output of an installed-tests runner to TAP.
#
#   <runner> | awk -v testname=<name> -f pass2tap.awk
#
# Input, one line per finished case plus a summary:
#   PASS <case>
#   FAIL <case> (exit N)
#   skip <case>
#   skip <case> (reason)
#   SUMMARY: pass=N fail=N skip=N
# Any other line becomes a TAP comment. With -v testname=<name> the TAP
# stream starts with the "<name>.tap .." header, which openQA's TAP
# parser requires.
#
# Exit status of the runner: feed it as a final "@@RC <status>" line
# (see run_installed_tests in helper.sh). Without that line the exit
# status is not checked.
#
# Portable POSIX awk. Escaping walks the characters instead of using
# gsub() replacements, whose backslash handling differs between gawk,
# mawk and busybox awk.
function esc(s,   out, i, c, n) {
    out = ""; n = length(s)
    for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        if (c == "\\") out = out "\\\\"
        else if (c == "#") out = out "\\#"
        else out = out c
    }
    return out
}
BEGIN {
    if (testname != "") { printf "%s.tap ..\n", testname; fflush() }
}
/^PASS / {
    n++; np++
    printf "ok %d - %s\n", n, esc(substr($0, 6)); fflush(); next
}
/^FAIL / {
    n++; nf++; f = 1
    printf "not ok %d - %s\n", n, esc(substr($0, 6)); fflush(); next
}
/^skip / {
    line = substr($0, 6)
    if (match(line, / \(.*\)$/)) {
        casename = substr(line, 1, RSTART - 1)
        reason = substr(line, RSTART + 2, RLENGTH - 3)
    } else {
        casename = line
        reason = ""
    }
    n++; ns++
    if (reason == "")
        printf "ok %d - %s # SKIP\n", n, esc(casename)
    else
        printf "ok %d - %s # SKIP %s\n", n, esc(casename), reason
    fflush(); next
}
/^SUMMARY:/ {
    seen = 1
    sp = sf = ss = -1
    if (match($0, /pass=[0-9]+/)) sp = substr($0, RSTART + 5, RLENGTH - 5) + 0
    if (match($0, /fail=[0-9]+/)) sf = substr($0, RSTART + 5, RLENGTH - 5) + 0
    if (match($0, /skip=[0-9]+/)) ss = substr($0, RSTART + 5, RLENGTH - 5) + 0
    next
}
/^@@RC / { rc = substr($0, 6) + 0; next }
{ printf "# %s\n", $0; fflush() }
END {
    if (!seen) {
        n++
        printf "not ok %d - %s runner summary missing\n", n, testname; fflush()
    } else if (sp != np || sf != nf || ss != ns) {
        n++
        printf "not ok %d - %s runner summary mismatch (summary pass=%d fail=%d skip=%d, saw pass=%d fail=%d skip=%d)\n", n, testname, sp, sf, ss, np, nf, ns
        fflush()
    }
    if (rc != 0 && !f) {
        n++
        printf "not ok %d - %s runner exited with %d\n", n, testname, rc; fflush()
    }
    if (!np && !nf) {
        n++
        printf "not ok %d - %s ran no case\n", n, testname; fflush()
    }
    printf "1..%d\n", n; fflush()
}
