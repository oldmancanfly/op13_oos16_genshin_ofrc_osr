# Pure POSIX awk patcher for /my_product/etc/permissions/oplus.product.features_gameeco_unique.xml
# Ensures <oplus-feature name="oplus.software.display.game.otsr_enable"/> is present.

BEGIN {
    has_otsr = 0
    inserted = 0
    n = 0
}

{
    sub(/\r$/, "")
    lines[++n] = $0
    if (index($0, "oplus.software.display.game.otsr_enable") > 0) {
        has_otsr = 1
    }
}

END {
    if (n == 0) {
        exit 1
    }
    for (i = 1; i <= n; i++) {
        line = lines[i]
        if (!has_otsr && !inserted && index(line, "oplus.software.display.game.osr_enable") > 0) {
            print line
            print "    <oplus-feature name=\"oplus.software.display.game.otsr_enable\"/>"
            inserted = 1
            continue
        }
        if (!has_otsr && !inserted && index(line, "</oplus-config>") > 0) {
            print "    <oplus-feature name=\"oplus.software.display.game.otsr_enable\"/>"
            inserted = 1
        }
        print line
    }
    if (!has_otsr && !inserted) {
        exit 2
    }
}
