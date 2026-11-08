
[ -f ~/.fzf.bash ] && source ~/.fzf.bash
# fzf's own bash integration (the file above was never created on this box):
if [ -r /home/linuxbrew/.linuxbrew/opt/fzf/shell/key-bindings.bash ]; then
  source /home/linuxbrew/.linuxbrew/opt/fzf/shell/key-bindings.bash
fi
# (the old `eval "$(/bin/brew shellenv)"` line pointed at a macOS path and
# printed an error in every interactive bash; linuxbrew is the one below)
eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
