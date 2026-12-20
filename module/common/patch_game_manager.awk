# Pure POSIX awk patcher for /my_product/etc/extension/sys_game_manager_config.json
# 1. Bumps top-level "version" to 2099010101
# 2. Inside "frameQuality": bumps "version" to "2099010101" and adds Genshin packages to "resv1"
# 3. Verifies "com.miHoYo.Yuanshen" policy exists in frameQualityConfig (exits 2 if missing)

function count_char(str, ch,    i, c, cnt) {
    cnt = 0
    for (i = 1; i <= length(str); i++) {
        if (substr(str, i, 1) == ch) cnt++
    }
    return cnt
}

function strip_strings(s,    out, i, c, in_str, esc) {
    out = ""
    in_str = 0
    esc = 0
    for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (in_str) {
            if (esc) {
                esc = 0
            } else if (c == "\\") {
                esc = 1
            } else if (c == "\"") {
                in_str = 0
            }
        } else {
            if (c == "\"") {
                in_str = 1
            } else {
                out = out c
            }
        }
    }
    return out
}

function merge_resv1(val,    res) {
    res = val
    if (index(res, "com.miHoYo.Yuanshen") == 0) {
        res = (res == "" ? "com.miHoYo.Yuanshen" : res ",com.miHoYo.Yuanshen")
    }
    if (index(res, "com.miHoYo.GenshinImpact") == 0) {
        res = (res == "" ? "com.miHoYo.GenshinImpact" : res ",com.miHoYo.GenshinImpact")
    }
    return res
}

BEGIN {
    depth = 0
    in_fq = 0
    fq_depth = -1
    bumped_top = 0
    bumped_fq_ver = 0
    updated_resv1 = 0
    has_ys_cfg = 0
}

{
    sub(/\r$/, "")
    line = $0
    stripped = strip_strings(line)
    opens = count_char(stripped, "{")
    closes = count_char(stripped, "}")

    # Top-level version at depth 1
    if (depth == 1 && !bumped_top && line ~ /"version"[ \t]*:[ \t]*[0-9]+/) {
        sub(/"version"[ \t]*:[ \t]*[0-9]+/, "\"version\": 2099010101", line)
        bumped_top = 1
    }

    # Detect entering "frameQuality" object
    if (!in_fq && line ~ /"frameQuality"[ \t]*:[ \t]*\{/) {
        in_fq = 1
        fq_depth = depth + opens - closes
    }

    # Inside frameQuality top level (direct children of frameQuality)
    if (in_fq) {
        if (index(line, "\"com.miHoYo.Yuanshen\"") > 0) {
            has_ys_cfg = 1
        }
        if (depth == fq_depth && !bumped_fq_ver && line ~ /"version"[ \t]*:[ \t]*"[^"]*"/) {
            sub(/"version"[ \t]*:[ \t]*"[^"]*"/, "\"version\": \"2099010101\"", line)
            bumped_fq_ver = 1
        }
        if (depth == fq_depth && !updated_resv1 && line ~ /"resv1"[ \t]*:[ \t]*"[^"]*"/) {
            # Extract existing value of resv1
            tmp = line
            sub(/^.*"resv1"[ \t]*:[ \t]*"/, "", tmp)
            sub(/".*$/, "", tmp)
            new_val = merge_resv1(tmp)
            sub(/"resv1"[ \t]*:[ \t]*"[^"]*"/, "\"resv1\": \"" new_val "\"", line)
            updated_resv1 = 1
        }
    }

    print line

    depth = depth + opens - closes
    if (in_fq && depth < fq_depth) {
        in_fq = 0
        fq_depth = -1
    }
}

END {
    if (!updated_resv1) {
        exit 3
    }
    if (!has_ys_cfg) {
        exit 2
    }
}
