# asdf is not installed on this box (the directory exists but has no asdf.sh),
# so sourcing it unguarded printed an error in every login shell.
[ -f "$HOME/.asdf/asdf.sh" ] && . "$HOME/.asdf/asdf.sh"
