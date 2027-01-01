import QtQuick

// Ocr — crop a region out of a screenshot and copy the recognised text.
// Ported from QuickSnip's OcrMode so the bar shell keeps a single capture UI.
QtObject {
    id: root

    // image: full-resolution screenshot, x/y/w/h: crop in image pixels.
    function getCommand(image, x, y, w, h, singleLine, rawMode, lang, notify) {
        const area = w * h
        const isSmall = area < 40000
        const isTiny = h < 30
        let upscale = ""
        if (isTiny)
            upscale = "-resize 400%"
        else if (isSmall)
            upscale = "-resize 200%"

        let psm = "6"
        if (isTiny || h < 50 || w / h > 10)
            psm = "7"

        let postProcess = ""
        if (rawMode)
            postProcess += " | sed 's/[[:space:]]*$//'"
        else
            postProcess += " | awk 'BEGIN{RS=\"\"; ORS=\"\\n\\n\"} {$1=$1; print}' | sed 's/[[:space:]]*$//'"
        if (singleLine)
            postProcess += " | tr '\\n' ' ' | sed 's/  */ /g; s/[[:space:]]*$//'"

        const finalPipe = postProcess + " | wl-copy"
        const tmp = "/dev/shm/edots-ocr-" + Date.now()

        let cmd = `
            magick "${image}" -crop ${w}x${h}+${x}+${y} ${upscale} -colorspace Gray -depth 8 "${tmp}.pnm"
            if [ "$(magick "${tmp}.pnm" -format "%[fx:mean<0.5?1:0]" info:)" = "0" ]; then
                magick "${tmp}.pnm" -negate "${tmp}.pnm"
            fi
            LANG_USE="${lang}"
            if [ "$LANG_USE" = "auto" ]; then
                AUTO_LANG=""
                for l in $(tesseract --list-langs 2>/dev/null | tail -n +2 | tr -d '\\r' | sort); do
                    [ "$l" = "osd" ] && continue
                    AUTO_LANG="\${AUTO_LANG:+\${AUTO_LANG}+}$l"
                done
                LANG_USE="\${AUTO_LANG:-eng}"
            fi
            TEXT=$(tesseract "${tmp}.pnm" - -l "$LANG_USE" --psm ${psm} --oem 1 2>/dev/null)
            if [ \$(printf '%s' "\$TEXT" | tr -d '[:space:]' | wc -c) -lt 3 ]; then
                magick "${tmp}.pnm" -negate "${tmp}.pnm"
                TEXT2=$(tesseract "${tmp}.pnm" - -l "$LANG_USE" --psm ${psm} --oem 1 2>/dev/null)
                if [ \$(printf '%s' "\$TEXT2" | tr -d '[:space:]' | wc -c) -gt \$(printf '%s' "\$TEXT" | tr -d '[:space:]' | wc -c) ]; then
                    TEXT="\$TEXT2"
                fi
            fi
            printf '%s' "$TEXT" ${finalPipe}
            rm -f "${tmp}.pnm"
        `
        if (notify) {
            cmd += `
            CLEAN_TEXT=\$(printf '%s' "\$TEXT" | tr '\\n' ' ' | sed 's/  */ /g')
            TEXT_BODY=\$(printf '%s' "\$CLEAN_TEXT" | head -c 100)
            [ \${#CLEAN_TEXT} -gt 100 ] && TEXT_BODY="\${TEXT_BODY}..."
            if [ -n "\$CLEAN_TEXT" ]; then
                notify-send -a "OCR" "Copied" "\$TEXT_BODY" -t 3000
            else
                notify-send -a "OCR" -u low "OCR" "No text found" -t 2500
            fi
            `
        }
        return cmd
    }

    // TSV-прогін для інтерактивного виділення слів (як QuickSnip startOcr):
    // два проходи (звичайний і негатив) паралельно, вибирається кращий за score.
    function getTsvCommand(image, x, y, w, h, lang) {
        const area = w * h
        const isSmall = area < 40000
        const isTiny = h < 30
        let upscale = ""
        if (isTiny)
            upscale = "-resize 400%"
        else if (isSmall)
            upscale = "-resize 200%"

        let psm = "3"
        if (isTiny || h < 50 || w / h > 10)
            psm = "7"
        else if (isSmall)
            psm = "6"

        return `
            SCORE_AWK='
                NR > 1 && $1 == "5" && $12 != "" {
                    conf = $11 + 0; w = $9 + 0; h = $10 + 0; y = $8 + 0; x = $7 + 0; word = $12; len = length(word)
                    if (h < 6 || w < 2 || conf < 15) next
                    word_score = len * conf
                    ratio = w / h
                    if (ratio > 0.2 && ratio < 15) word_score *= 1.2
                    tmp = word; gsub(/[a-zA-Z0-9]/, "", tmp); noise_chars = length(tmp)
                    if (len > 1 && noise_chars / len > 0.7) word_score *= 0.3
                    total += word_score; count++
                    bucket = int(y / (h > 0 ? h : 10)); lines[bucket]++
                }
                END {
                    line_bonus = 0
                    for (b in lines) {
                        if (lines[b] >= 2) line_bonus += lines[b] * 100
                        if (lines[b] >= 5) line_bonus += lines[b] * 200
                    }
                    printf "%d", total + line_bonus
                }
            '

            LANG_USE="${lang}"
            if [ "$LANG_USE" = "auto" ]; then
                AUTO_LANG=""
                for l in $(tesseract --list-langs 2>/dev/null | tail -n +2 | tr -d '\\r' | sort); do
                    [ "$l" = "osd" ] && continue
                    AUTO_LANG="\${AUTO_LANG:+\${AUTO_LANG}+}$l"
                done
                LANG_USE="\${AUTO_LANG:-eng}"
            fi

            tmpA="/dev/shm/edots-ocr-a-$$.pnm"
            tmpB="/dev/shm/edots-ocr-b-$$.pnm"
            outA="/dev/shm/edots-ocr-a-$$"
            outB="/dev/shm/edots-ocr-b-$$"
            trap 'rm -f "$tmpA" "$tmpB" "$outA.tsv" "$outB.tsv"' EXIT

            magick "${image}" -crop ${w}x${h}+${x}+${y} +repage -colorspace Gray ${upscale} -depth 8 \\
                \\( +clone -negate -write "$tmpB" \\) "$tmpA" || exit 1

            tesseract "$tmpA" "$outA" -l "$LANG_USE" --psm ${psm} --oem 1 -c preserve_interword_spaces=1 tsv 2>/dev/null &
            PID1=$!
            tesseract "$tmpB" "$outB" -l "$LANG_USE" --psm ${psm} --oem 1 -c preserve_interword_spaces=1 tsv 2>/dev/null &
            PID2=$!
            wait $PID1
            wait $PID2

            SCORE_A=$(awk -F'\\t' "$SCORE_AWK" "$outA.tsv" 2>/dev/null || echo 0)
            SCORE_B=$(awk -F'\\t' "$SCORE_AWK" "$outB.tsv" 2>/dev/null || echo 0)

            if [ "\${SCORE_A:-0}" -ge "\${SCORE_B:-0}" ]; then
                cat "$outA.tsv" 2>/dev/null
            else
                cat "$outB.tsv" 2>/dev/null
            fi
        `
    }
}
