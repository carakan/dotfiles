export ZSH_DISABLE_COMPFIX=true
# Path to your oh-my-zsh installation.
export ZSH=/home/carakan/.oh-my-zsh
# Set name of the theme to load.
# Look in ~/.oh-my-zsh/themes/
# Optionally, if you set this to "random", it'll load a random theme each
# time that oh-my-zsh is loaded.
# Another powerful theme
# ZSH_THEME="clean"
export ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#8e8a70,bold,italic"
export ZSH_AUTOSUGGEST_STRATEGY=(match_prev_cmd history completion)
export ZSH_AUTOSUGGEST_USE_ASYNC=true

export DISABLE_UPDATE_PROMPT=true

export ZSH_THEME="powerlevel10k/powerlevel10k"

export ZSH_TMUX_DEFAULT_SESSION_NAME=main
export ZSH_TMUX_AUTOCONNECT=true
# Autostart off: with it on, the plugin drops the outer shell into tmux and
# quits it, so everything below this point (PATH, ROCm vars, the taillog
# aliases) only ever ran inside tmux panes. Start tmux explicitly instead.
export ZSH_TMUX_AUTOSTART=false

# export TERM=xterm-256color-italic
export TERM="tmux-256color"

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion. Case
# sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment the following line to disable bi-weekly auto-update checks.
# DISABLE_AUTO_UPDATE="true"

# Uncomment the following line to change how often to auto-update (in days).
# export UPDATE_ZSH_DAYS=13

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# The optional three formats: "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load? (plugins can be found in ~/.oh-my-zsh/plugins/*)
# Custom plugins may be added to ~/.oh-my-zsh/custom/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
# Plugins for tools that are not installed on this box (dnf, github, gem,
# mix, rails, macos, asdf) were removed: the `github` plugin printed a
# deprecation banner on every shell start and the rest were inert.
plugins=( zsh-interactive-cd bgnotify history vscode alias-tips sudo
          node npm git brew tmux zsh-autosuggestions zsh-completions )

# User configuration

export PATH="$PATH:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
# export MANPATH="/usr/local/man:$MANPATH"

source $ZSH/oh-my-zsh.sh

# You may need to manually set your language environment
export LANGUAGE=en_US.UTF-8
export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8

setopt HIST_IGNORE_SPACE

# Compilation flags
# export ARCHFLAGS="-arch x86_64"
if [ -r /usr/local/opt/mcfly/mcfly.zsh ]; then
  . /usr/local/opt/mcfly/mcfly.zsh
fi

# ssh
# export SSH_KEY_PATH="~/.ssh/dsa_id"

export EDITOR="nvim"
export BUNDLER_EDITOR="nvim"

# enable control-s and control-q
stty start undef
stty stop undef
setopt noflowcontrol

# load aliases
[[ -f ~/.aliases ]] && source ~/.aliases

# 10ms for key sequences
KEYTIMEOUT=1

# android
# export JAVA_HOME=$(/usr/libexec/java_home)
# export ANDROID_HOME=/usr/local/share/android-sdk
# export ANDROID_SDK_ROOT="/usr/local/share/android-sdk"

# Erlang elixir
export ERL_AFLAGS="-kernel shell_history enabled -kernel shell_history_file_bytes 1024000"

# The agent is the systemd user service (see SSH_AUTH_SOCK below): one agent,
# one socket, keys added once with `ssh-add`. The old per-shell
# `eval ssh-agent; ssh-add -A` spawned a throwaway agent for every interactive
# shell and then had its socket overridden, so the key ended up in an orphan
# agent that nothing used.

[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh
# fzf's own shell integration (the file above was never created on this box,
# so Ctrl-R/Ctrl-T had no bindings at all):
if [ -r /home/linuxbrew/.linuxbrew/opt/fzf/shell/key-bindings.zsh ]; then
  source /home/linuxbrew/.linuxbrew/opt/fzf/shell/key-bindings.zsh
fi
export FZF_DEFAULT_OPTS='--no-bold --prompt=" "'
# The palette lives here and nowhere else: fzf reads FZF_COLORS itself, so the
# shell's own fzf (Ctrl-R, Ctrl-T, Alt-C) and the tmux-fzf popups get it from
# the environment without either spelling out --color.
export FZF_COLORS='fg:#FEF9E1,bg:#282828,hl:italic:#a9b665,fg+:#FEF9E1,bg+:#282828,hl+:italic:#a9b665,pointer:#d4be98,preview-bg:#202020,gutter:#282828,info:#a9b665,query:#d4be98'
export FZF_TMUX=1
export FZF_DEFAULT_COMMAND="rg --files --no-ignore-vcs --hidden --follow --ignore-file $HOME/.ignore"
export BAT_CONFIG_PATH="/home/carakan/.bat.conf"
export FZF_COMPLETION_OPTS="--preview-window noborder --preview '(bat {} || cat {} || tree -C {}) 2> /dev/null | head -200'"
export FZF_CTRL_T_OPTS="$FZF_COMPLETION_OPTS"
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"

# --- tmux-fzf: hand the shell's fzf settings to the pickers ---------------
# The pickers run in the tmux server (run-shell), which does not see this
# shell's environment — so what they need is pushed into the tmux stores below.
# Colors and plain options are NOT copied into a TMUX_FZF_* string: FZF_COLORS
# and FZF_DEFAULT_OPTS are pushed as they are and fzf reads them itself, which
# keeps one palette and one options definition for the shell and the popups.
#
# What remains here is only what the plugin cannot know: the popup geometry you
# prefer on a desktop, and the same for a compact client (a phone over Termius, a
# short split terminal). Both are eval'd by every picker, so the frame is built
# once into $frame rather than repeated. Delete either line to fall back to the
# plugin's built-in layout for that case.
frame="--border=rounded --border-label=' fzf ' --border-label-pos=3 --separator='─'"
export TMUX_FZF_OPTIONS="-p -w 60% -h 60% -m --layout=reverse $frame"
export TMUX_FZF_COMPACT_OPTIONS="-p -w 96% -h 88% -m --info=inline --layout=reverse $frame"
unset frame

# update-environment is NOT an alternative: it copies from the *terminal's*
# environment, which never had these values (they are exported later, by the
# interactive shell). One var per call — set-environment takes a single
# name/value pair, even on tmux 3.8. The session lookup is guarded because
# $TMUX survives into ssh/container shells whose server is long gone, and an
# unguarded call would print "error connecting" on every prompt. The global store
# alone is enough for the popups (a new pane inherits it, tmux 3.8); the session
# store is set as well so panes opened by other means see the same values.
if [ -n "$TMUX" ]; then
    _tmfzf_session="$(tmux display-message -p '#S' 2>/dev/null)" || _tmfzf_session=""
    if [ -n "$_tmfzf_session" ]; then
        for _tmfzf_var in FZF_COLORS FZF_DEFAULT_OPTS TMUX_FZF_OPTIONS TMUX_FZF_COMPACT_OPTIONS; do
            tmux set-environment -g "$_tmfzf_var" "${(P)_tmfzf_var}" 2>/dev/null
            tmux set-environment -t "$_tmfzf_session" "$_tmfzf_var" "${(P)_tmfzf_var}" 2>/dev/null
        done
    fi
    unset _tmfzf_session _tmfzf_var
fi

export RIPGREP_CONFIG_PATH=~/.config/.ripgreprc

eval "$(direnv hook zsh)"

function update_brach(){
  git checkout master && git pull && git checkout - && git rebase master
}

export TERMINFO="$HOME/.terminfo"

# homebrew
eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
export HOMEBREW_AUTO_UPDATE_SECS=600000

# Change open files limit and user processes limit.
# See: https://gist.github.com/tombigel/d503800a282fcadbee14b537735d202c
ulimit -n 200000
ulimit -u 8192

# shared ssh-agent (systemd user service) — passphrase once per boot
export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"

export HOMEBREW_BAT=1
export HOMEBREW_DISPLAY_INSTALL_TIMES=1
export HOMEBREW_INSTALL_FROM_API=1

export PATH="$HOME/.yarn/bin:$HOME/.config/yarn/global/node_modules/.bin:$PATH"

# autostart tmux
if [[ -z "$TMUX" ]]; then
  local n=${1-Main}
  if tmux has-session -t $n 2>/dev/null; then
    exec tmux a -t $n
  else
    exec tmux new -s $n
  fi
fi

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# asdf 0.20 (Go rewrite) ships no asdf.sh; integration is just its shims dir.
[[ -d "$HOME/.asdf/shims" ]] && export PATH="$HOME/.asdf/shims:$PATH"

eval "$(zsh-patina activate)"

# ROCm
export HSA_OVERRIDE_GFX_VERSION=10.3.0

# Python: pin python/python3/pip/pip3 to Homebrew python@3.13 (3.13.14).
# Brew's unversioned `python3` follows the newest python@ keg (3.14), so put
# python@3.13's unversioned shims first on PATH. Covers shebang scripts and
# non-interactive children too (aliases would not). The opt/ path is stable
# across brew upgrades; if the keg is ever removed, PATH falls through.
export PATH="/home/linuxbrew/.linuxbrew/opt/python@3.13/libexec/bin:$PATH"
export HCC_AMDGPU_TARGET=gfx1030

export HIP_VISIBLE_DEVICES=0
export GFX_ARCH=gfx1030
export ROCM_VERSION=10.2.0


# hipconfig lives in /opt/rocm/bin. Between a ROCm purge and its reinstall
# that path is empty, and an unguarded $(hipconfig -l) throws
# "command not found: hipconfig" in every new shell (seen 2026-12-12 during
# the 10.1 -> 10.2 swap). Guard it.
if command -v hipconfig >/dev/null 2>&1; then
  export CMAKE_HIP_COMPILER="$(hipconfig -l)/clang++"
  export HIPCXX="$(hipconfig -l)/clang"
  export HIP_PATH="$(hipconfig -p)"
fi
# HIP_VISIBLE_DEVICES=0 (set above) selects the 6800 XT; do NOT set it to $(hipconfig -R):
# that returns a filesystem path, and an empty/invalid value hides ALL GPUs from PyTorch


# ROCm 10 devel headers/libs (global, hardlink copy of the rocm-sdk-devel wheel).
# Lets ANY project/venv source-build HIP packages (cupy, flash-attn, aiter...);
# survives venv deletion. CPATH/LIBRARY_PATH are compile-time only, no runtime effect.
# Same for the devel tree: it is rebuilt from the rocm-sdk-devel wheel, and it
# is absent while ROCm is being reinstalled.
[ -f "$HOME/rocm-devel/env.sh" ] && source "$HOME/rocm-devel/env.sh"

# export PYTORCH_HIP_ALLOC_CONF=expandable_segments:True  # POISON: nondeterministic black/garbage renders on ROCm 10 nightly — proven 2026-09-13, do not enable

# export TORCH_BLAS_PREFER_HIPBLASLT=0
# export TORCH_BLAS_PREFER_CUBLASLT=1
export PYTORCH_ALLOC_CONF=garbage_collection_threshold:0.9,max_split_size_mb:512
export PATH=$PATH:/opt/rocm/bin
export PATH="/home/carakan/.local/bin:$PATH"
export PATH=/opt/rocm/bin:$PATH
export ROCM_HOME=/opt/rocm
export LD_LIBRARY_PATH=/opt/rocm/lib

# ComfyUI session log. runme.sh writes a fresh comfy_<timestamp>.log per launch
# and points logs/comfy_latest.log at it; tail -F reopens that name, so the
# alias follows the current session's log instead of the file that was newest
# when the alias was expanded.
alias taillog='tail -F ~/Desktop/ComfyUI/logs/comfy_latest.log'
alias taillogg='tail -F ~/Desktop/ComfyUI/logs/comfy_latest.log | grep --line-buffered -aE "Prompt executed|it/s|[Ee]rror"'

