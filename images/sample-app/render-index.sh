#!/bin/sh
# Renders the hello page from NAME (and optional APP_NAME) at container start.
#
# The nginx entrypoint runs every executable *.sh in /docker-entrypoint.d/
# before it starts nginx, so this script is linked there as
# 40-render-index.sh. The Dockerfile also runs it once at build time, so the
# image always ships a working "Hello, world" page: if this run cannot write
# the page (a read-only root filesystem), it says so and leaves that one.
#
# Safety: the values are never passed to eval, a shell expansion or a sed
# replacement. awk reads them from ENVIRON, cleans them up character by
# character (whitespace collapsed, control characters dropped, cut to a fixed
# length on UTF-8 character boundaries, & < > " ' { } turned into entities) and
# splices them into the template with index()/substr(), which treat both the
# placeholder and the value as plain text.
set -eu

TEMPLATE=${TEMPLATE:-/usr/share/sample-app/index.html.tmpl}
OUT=${OUT:-/usr/share/nginx/html/index.html}

TMP="$OUT.tmp.$$"
trap 'rm -f "$TMP"' EXIT

awk -v name_max=40 -v app_max=63 '
function clean(raw, max, fallback,    s, i, c, n, out) {
  # Any run of whitespace or control characters becomes one space.
  gsub(/[[:space:][:cntrl:]]+/, " ", raw)
  sub(/^ /, "", raw)
  sub(/ $/, "", raw)
  if (raw == "") raw = fallback
  # Cut to max characters. Bytes 0x80-0xBF continue a UTF-8 character, so
  # only the other bytes start a new one; a cut never splits a character.
  n = 0; s = ""
  for (i = 1; i <= length(raw); i++) {
    c = substr(raw, i, 1)
    if (!(c >= "\200" && c < "\300")) { if (n == max) break; n++ }
    s = s c
  }
  sub(/ $/, "", s)
  # HTML-escape character by character via a fixed table.
  out = ""
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    out = out ((c in ESC) ? ESC[c] : c)
  }
  return out
}
function splice(line, token, value,    i, out) {
  out = ""
  while ((i = index(line, token)) > 0) {
    out = out substr(line, 1, i - 1) value
    line = substr(line, i + length(token))
  }
  return out line
}
BEGIN {
  ESC["&"] = "&amp;"; ESC["<"] = "&lt;"; ESC[">"] = "&gt;"
  ESC["\""] = "&quot;"; ESC["\047"] = "&#39;"
  # Braces too, so a value can never form a {{PLACEHOLDER}} of its own.
  ESC["{"] = "&#123;"; ESC["}"] = "&#125;"
  name = clean(ENVIRON["NAME"], name_max, "world")
  app  = clean(ENVIRON["APP_NAME"], app_max, "hello-world")
}
{
  line = splice($0, "{{NAME}}", name)
  print splice(line, "{{APP_NAME}}", app)
}
' "$TEMPLATE" > "$TMP" 2>/dev/null && mv -f "$TMP" "$OUT" || {
  # A page that can't be written (a read-only root filesystem) is no reason to stop the
  # container: the entrypoint runs this under set -e, so exiting here would keep nginx from
  # starting. The "Hello, world" page built into the image is served instead.
  echo "$0: could not write $OUT; serving the page built into the image" >&2
}
trap - EXIT
