export XCURSOR_THEME=macOS
export XCURSOR_SIZE=24
[ -r "$HOME/.config/i3/i3-palette" ] && xrdb -merge "$HOME/.config/i3/i3-palette"
exec dbus-run-session i3
