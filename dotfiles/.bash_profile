# Login shell: load .bashrc, start X on tty1.

[[ -f ~/.bashrc ]] && . ~/.bashrc
if [[ -z "$DISPLAY" && "${XDG_VTNR:-}" == "1" ]]; then
	exec startx
fi
