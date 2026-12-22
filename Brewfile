tap "asmvik/formulae", trusted: true
tap "can1357/tap"
tap "felixkratz/formulae", "https://github.com/FelixKratz/homebrew-formulae"
tap "gentleman-programming/tap", "https://github.com/Gentleman-Programming/homebrew-tap", trusted: true
tap "grishka/grishka", trusted: true
tap "jstkdng/programs"
tap "koekeishiya/formulae", "https://github.com/asmvik/homebrew-formulae.git"
tap "michel-kraemer/zsh-patina", trusted: { formulae: ["zsh-patina"] }
tap "morantron/tmux-fingers"
tap "rbenv/tap", trusted: true
# Extendable version manager with support for Ruby, Node.js, Erlang & more
brew "asdf"
# Improved shell history for zsh, bash, fish and nushell
brew "atuin"
# Official Amazon AWS command-line interface
brew "awscli"
# Bourne-Again SHell, a UNIX command interpreter
brew "bash"
# Clone of cat(1) with syntax highlighting and Git integration
brew "bat"
# Get/set bluetooth power and discoverable state
brew "blueutil"
# Resource monitor. C++ version and continuation of bashtop and bpytop
brew "btop"
# Core application library for C
brew "glib"
# OpenType text shaping engine
brew "harfbuzz"
# Framework for layout and rendering of i18n text
brew "pango"
# Library to render SVG files using Cairo
brew "librsvg"
# Versatile and fast Unicode/ASCII/ANSI graphics renderer
brew "chafa"
# Fast and statically typed, compiled language with Ruby-like syntax
brew "crystal"
# Load/unload environment variables based on $PWD
brew "direnv"
# Command-line tool to interact with exercism.io
brew "exercism"
# XML 1.0 parser
brew "expat"
# Modern, maintained replacement for ls
brew "eza"
# Simple, fast and user-friendly alternative to find
brew "fd"
# Command-line fuzzy finder written in Go
brew "fzf"
# GNU compiler collection
brew "gcc"
# GitHub command-line tool
brew "gh"
# Distributed revision control system
brew "git"
# Syntax-highlighting pager for git and diff output
brew "git-delta"
# Audit git repos for secrets
brew "gitleaks"
# GNU implementation of the famous stream editor
brew "gnu-sed"
# GNU Transport Layer Security (TLS) Library
brew "gnutls"
# GNU Privacy Guard (OpenPGP)
brew "gnupg", link: false
# Open source programming language to build simple/reliable/efficient software
brew "go"
# Library access to GnuPG
brew "gpgme"
# Protocol buffers (Google's data interchange format)
brew "protobuf"
# Next generation open source RPC library and framework
brew "grpc", link: false
# Improved top (interactive process viewer)
brew "htop"
# Configurable static site generator
brew "hugo"
# ISO/IEC 23008-12:2017 HEIF file format decoder and encoder
brew "libheif"
# Tools and libraries to manipulate images in select formats
brew "imagemagick"
# Lightweight and flexible command-line JSON processor
brew "jq"
# Kubernetes command-line interface
brew "kubernetes-cli"
# Simple terminal UI for git commands
brew "lazygit"
# LLVM's OpenMP runtime library
brew "libomp"
# High-performance theorem prover
brew "z3"
# Next-gen compiler infrastructure
brew "llvm"
# Powerful, lightweight programming language
brew "lua"
# Just-In-Time Compiler (JIT) for the Lua programming language
brew "luajit"
# Package manager for the Lua programming language
brew "luarocks"
# Bare libuv bindings for lua
brew "luv"
# Incremental parsing library
brew "tree-sitter"
# Ambitious Vim-fork focused on extensibility and agility
# NOT built by brew: the keg is a symlink to the downloaded nightly
# (~/.local/opt/nvim-nightly), so `nvim` is v0.13-dev while brew still
# reports the last stable version (the keg directory name must keep matching
# it, or brew rebuilds from source - no Intel bottle).
# Refresh: packages/nvim/update-nightly.sh (idempotent, re-downloads + re-wires).
# `brew pin neovim` keeps `brew upgrade` from replacing the symlink with a
# compiled build. HOMEBREW_NO_INSTALL_CLEANUP=1 (packages/sh/zshrc-darwin)
# keeps brew's automatic post-install cleanup from deleting the keg.
brew "neovim"
# Open-source, cross-platform JavaScript runtime environment
# NOT built by brew on this Intel machine: no bottles -> 10-20 min source
# build. The keg is a symlink into ~/.asdf/installs/nodejs/<version> (with a
# copied INSTALL_RECEIPT.json); same treatment for bun and python@3.14 below.
# Keep the keg name == receipt stable == formula stable, or brew rebuilds it.
# Procedure + traps: docs/brew-intel-symlink-workaround.md
brew "node"
# Bun — JS runtime + package manager. Symlinked to the asdf install for the
# same reason as node (no Intel bottle -> source build).
brew "bun"
# Interactive GPU process monitor
brew "nvtop"
# Search tool like grep and The Silver Searcher
brew "ripgrep"
# AI coding agent, built for the terminal.
# NOT via brew: opencode 2.x is source-only on the brew side (no bottle on
# Intel, and the build pulls the whole llvm->rust->bun->zig chain from
# source, which fails repeatedly). Installed from npm instead — see
# packages/opencode/INSTALL.md. Keep this comment in sync if the situation
# changes: if homebrew-core ever ships an Intel bottle for 2.x, brew is the
# better option again.
# brew "opencode"
# Powerful, clean, object-oriented scripting language
brew "ruby"
# Sync Postgres data between databases
brew "pgsync"
# Open-source vector similarity search for Postgres
brew "pgvector"
# AI agent toolkit
brew "pi-coding-agent"
# PDF rendering library (based on the xpdf-3.0 code base)
brew "poppler"
# Object-relational database system
brew "postgresql@14"
# Object-relational database system
brew "postgresql@18", restart_service: :changed
# Interpreted, interactive, object-oriented programming language
# NOT built by brew on this Intel machine: no bottles -> source build. The keg
# is a symlink into ~/.asdf/installs/python/<version> (with a copied
# INSTALL_RECEIPT.json); same treatment as node and bun above. Keep the keg
# name == receipt stable == formula stable, or brew rebuilds it.
# Procedure + traps: docs/brew-intel-symlink-workaround.md
brew "python@3.14"
# Persistent key-value database, with built-in net interface
brew "redis", restart_service: :changed
# Safe, concurrent, practical language
brew "rust"
# Terminal multiplexer
brew "tmux"
# Parser generator tool
brew "tree-sitter-cli"
# Maintained ctags implementation
brew "universal-ctags"
# Simple terminal image viewer written in Rust
brew "viu"
# Internet file retriever
brew "wget"
# UNIX shell (command interpreter)
brew "zsh"
# Blazingly fast Zsh syntax highlighter
brew "zsh-patina"
# Fish shell like syntax highlighting for zsh
brew "zsh-syntax-highlighting"
# Simple hotkey-daemon for macOS.
brew "asmvik/formulae/skhd"
# A tiling window manager for macOS based on binary space partitioning.
# yabai: installed manually since 2026-10-09 — Christian-SC26 fork v7.3.3
# (notarized release) to /usr/local/bin/yabai:
# https://github.com/Christian-SC26/yabai/releases — brew uninstall yabai was run;
# do NOT re-add `brew "asmvik/formulae/yabai"` or bundle will downgrade to 7.1.25.
# Apple Silicon (M3 Pro): brew-managed since 2026-12-15 instead —
# `brew install christian-sc26/formulae/yabai` (signed fork release v7.11.0;
# tap formulae need Xcode >= 27 on macOS 27 — Xcode 27.3 installed, old 15.4
# kept at /Applications/Xcode_old.app). No formula line here on purpose:
# on Intel the manual /usr/local/bin/yabai + its sudoers sha256 pin must stay.
# Coding agent with the IDE wired in
brew "can1357/tap/omp", trusted: true
# A window border system for macOS
brew "felixkratz/formulae/borders", trusted: true
# Persistent memory for AI coding agents. Agent-agnostic, single binary, zero dependencies.
brew "gentleman-programming/tap/engram"
# Gentle-AI — Ecosystem, Frameworks, Workflows for AI coding agents.
brew "gentleman-programming/tap/gentle-ai"
# Gentleman Guardian Angel - Provider-agnostic code review using AI (Claude, Gemini, Codex, OpenCode, Ollama)
brew "gentleman-programming/tap/gga"
# mouseless terminal interaction
brew "morantron/tmux-fingers/tmux-fingers", trusted: true
# SSL/TLS cryptography library
brew "rbenv/tap/openssl@1.0", trusted: true
# Cryptography and SSL/TLS Toolkit
brew "rbenv/tap/openssl@1.1", trusted: true
# Password manager that keeps all passwords secure behind one password
cask "1password@7"
# Transfer files from and to an Android smartphone
cask "android-file-transfer"
# Chromium based browser
cask "arc"
# Desktop password and login vault
cask "bitwarden"
# Run Stable Diffusion locally
cask "draw-things"
# Web browser
cask "firefox"
# Per-app volume mixer + 10-band EQ. NOT via brew: the `finetune` cask is
# upstream ronitsingh10/FineTune 1.9.0; the MinecraftNerrd1337 fork v2.0.2
# (EQ Manager, convolution, Equalizer APO, DAC volume plugins) is installed
# manually to /Applications/FineTune.app from
# https://github.com/MinecraftNerrd1337/FineTune/releases (self-signed
# "FineTune ZebraPaw", not notarized - strip com.apple.quarantine after copy).
# `brew uninstall --cask finetune` was run so bundle/upgrade cannot put
# upstream back. Settings: packages/finetune/apply-settings.sh.
# Terminal emulator that uses platform-native UI and GPU acceleration
cask "ghostty"
# Free and open-source media player
cask "iina"
# Tool to optimise images to a smaller size
cask "imageoptim"
# Keyboard customiser
cask "karabiner-elements"
# GPU-based terminal emulator
cask "kitty"
# Host-based application firewall
cask "little-snitch"
# Open-source cross-platform alternative to AirDrop
cask "localsend"
# Clipboard manager
cask "maccy"
# Open-source Dropbox client
cask "maestral"
# Minimal installer for conda specific to conda-forge
cask "miniforge"
# Unofficial Google Nearby Share app
cask "grishka/grishka/neardrop"
# Multimedia player
cask "vlc"
# Native desktop client for WhatsApp
cask "whatsapp"
# Video communication and virtual meeting platform
cask "zoom"
vscode "bradlc.vscode-tailwindcss"
vscode "carakan.new-railscasts"
vscode "castwide.solargraph"
vscode "celianriboulet.webvalidator"
vscode "dakara.transformer"
vscode "danishsarwar.reverse-search"
vscode "dbaeumer.vscode-eslint"
vscode "donjayamanne.githistory"
vscode "dunstontc.viml"
vscode "esbenp.prettier-vscode"
vscode "github.vscode-pull-request-github"
vscode "glavin001.unibeautify-vscode"
vscode "jakebecker.elixir-ls"
vscode "jianbingfang.dupchecker"
vscode "karunamurti.haml"
vscode "kbysiec.vscode-search-everywhere"
vscode "koichisasada.vscode-rdbg"
vscode "mechatroner.rainbow-csv"
vscode "meermustan.replaceconditionally"
vscode "mjmcloug.vscode-elixir"
vscode "ms-ossdata.vscode-pgsql"
vscode "ms-python.debugpy"
vscode "ms-python.python"
vscode "ms-python.vscode-pylance"
vscode "ms-python.vscode-python-envs"
vscode "naumovs.color-highlight"
vscode "octref.vetur"
vscode "pkief.material-icon-theme"
vscode "shopify.ruby-extensions-pack"
vscode "shopify.ruby-lsp"
vscode "sorbet.sorbet-vscode-extension"
vscode "tamasfe.even-better-toml"
vscode "vscodevim.vim"
vscode "yzhang.markdown-all-in-one"
cargo "serie"
npm "@ifi/oh-pi-themes"
npm "@prettier/plugin-ruby"
npm "corepack"
npm "eslint"
npm "markdownlint"
npm "neovim"
npm "prettier"
npm "stylelint"
npm "typescript"
npm "vue-language-server"
