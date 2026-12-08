#!/usr/bin/env sh
# umprop - wlprop-style window inspector for the Umbriel compositor.
# Run it, click a window, get its JSON. Needs: umbriel, jq, slurp.
#
#   umprop                 # full JSON of the clicked window
#   umprop | jq -r .app_id # just the app_id
#
# Started without a terminal (e.g. from a key binding), the result is shown
# in a GUI window instead: $UMPROP_VIEWER if set, else zenity, else yad,
# else a notification with the app_id.

set -eu

# "No terminal" = neither stdin nor stdout is a tty. Checking stdin too keeps
# `umprop | jq ...` in a terminal printing to the pipe instead of popping up a window.
if [ -t 0 ] || [ -t 1 ]; then gui=0; else gui=1; fi

die() {
    if [ "$gui" = 1 ] && command -v notify-send >/dev/null 2>&1; then
        notify-send "umprop" "$1"
    fi
    echo "umprop: $1" >&2
    exit 1
}

for cmd in umbriel jq slurp; do
    command -v "$cmd" >/dev/null 2>&1 || die "missing $cmd"
done

windows=$(umbriel windows --json)

# slurp accepts "x,y wxh label" lines; -f %l prints the label (window id) of the pick.
id=$(printf '%s\n' "$windows" \
    | jq -r '.[] | select(.visible and (.minimized | not) and (.tab_hidden | not))
             | "\(.x),\(.y) \(.w)x\(.h) \(.id)"' \
    | slurp -r -f '%l') || exit 1   # Esc: exit quietly

[ -n "$id" ] || die "no window selected"

result=$(printf '%s\n' "$windows" | jq --arg id "$id" '.[] | select(.id == $id)')

if [ "$gui" = 0 ]; then
    printf '%s\n' "$result"
elif [ -n "${UMPROP_VIEWER:-}" ]; then
    printf '%s\n' "$result" | sh -c "$UMPROP_VIEWER"
elif command -v zenity >/dev/null 2>&1; then
    printf '%s\n' "$result" | zenity --text-info --title="umprop" --width=600 --height=800
elif command -v yad >/dev/null 2>&1; then
    printf '%s\n' "$result" | yad --text-info --title="umprop" --width=600 --height=800
elif command -v notify-send >/dev/null 2>&1; then
    notify-send "umprop" "app_id: $(printf '%s\n' "$result" | jq -r .app_id)"
else
    die "no viewer found (install zenity or yad, or set UMPROP_VIEWER)"
fi
