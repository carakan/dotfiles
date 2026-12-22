#!/usr/bin/env bash

# ~/.macos — https://mths.be/macos
# Apple Silicon variant of ./macos.sh, which stays tuned for Intel + macOS 15.
# Tuned for macOS 27 on Apple Silicon (arm64). Intel-only keys are gated below.
# Last sync: 2026-12 (macOS 27.2, M3 Pro)
#
# Two classes of settings are handled differently from upstream:
#   - `dw` / `dwc` replace `defaults write`: CFPreferences refuses writes to
#     TCC-protected containers (Safari, Mail, TextEdit, System Settings,
#     Accessibility) unless the caller has Full Disk Access. Those domains are
#     recorded and reported at the end instead of aborting the script.
#   - `try_priv` runs pmset/systemsetup/nvram keys that do not exist on every
#     OS/architecture (Apple Silicon has no standbydelay, autorestart or
#     settable hibernatemode) and reports the skip.
#
# Opt-in switches (export before running):
#   SPOTLIGHT_REINDEX=1   drop and rebuild the Spotlight index (hours)
#   ENABLE_TOUCHID_SUDO=1 add pam_tid.so to /etc/pam.d/sudo_local

# Strict mode: exit on error, undefined vars are bugs, pipelines propagate failures
set -euo pipefail

# Warn (don't abort) if running on a macOS this file was not tuned for
EXPECTED_MAJOR=27
MACOS_VER="$(sw_vers -productVersion)"
MACOS_MAJOR="${MACOS_VER%%.*}"
ARCH="$(uname -m)"
if [[ "${MACOS_MAJOR}" != "${EXPECTED_MAJOR}" ]]; then
	echo "Warning: this script is tuned for macOS ${EXPECTED_MAJOR}, detected ${MACOS_VER}." >&2
	echo "Some keys may differ on other releases. Continuing anyway..." >&2
fi

# Domains whose prefs the OS blocks (space-separated, deduplicated)
SKIPPED_DOMAINS=""
_note_skip() {
	case " ${SKIPPED_DOMAINS} " in
		*" $1 "*) ;;
		*) SKIPPED_DOMAINS="${SKIPPED_DOMAINS} $1" ;;
	esac
}

# defaults write, but a TCC-protected domain is reported instead of fatal.
# Once a domain is recorded, its remaining writes are skipped — retrying every
# Safari key would just fail forty times against the same container.
dw() {
	local domain="$1"
	shift
	case " ${SKIPPED_DOMAINS} " in
		*" ${domain} "*) return 0 ;;
	esac
	defaults write "${domain}" "$@" 2>/dev/null || _note_skip "${domain}"
}
dwc() {
	local domain="$1"
	shift
	case " ${SKIPPED_DOMAINS} " in
		*" ${domain} "* | *" ${domain}:currentHost "*) return 0 ;;
	esac
	defaults -currentHost write "${domain}" "$@" 2>/dev/null || _note_skip "${domain}:currentHost"
}

# Privileged setting that may not exist on this macOS/architecture
try_priv() {
	"$@" >/dev/null 2>&1 || echo "  skipped (unsupported on ${ARCH}/${MACOS_VER}): $*" >&2
}

# Close any open System Settings panes to prevent override conflicts
osascript -e 'tell application "System Settings" to quit' 2>/dev/null || true
osascript -e 'tell application "System Preferences" to quit' 2>/dev/null || true

# Ask for the administrator password upfront
sudo -v

# Keep-alive: update existing sudo time stamp until .macos has finished
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

###############################################################################
# General UI/UX                                                               #
###############################################################################

# Disable the sound effects on boot
# Apple Silicon reads StartupMute; SystemAudioVolume is Intel-era NVRAM and
# is not present on arm64.
if [[ "${ARCH}" == "arm64" ]]; then
	try_priv sudo nvram StartupMute=%01
else
	try_priv sudo nvram SystemAudioVolume=" "
	try_priv sudo nvram StartupMute=%01
fi

# Set sidebar icon size to medium (1=small, 2=medium, 3=large)
dw NSGlobalDomain NSTableViewDefaultSizeMode -int 2

# Always show scrollbars (WhenScrolling/Automatic/Always)
dw NSGlobalDomain AppleShowScrollBars -string "WhenScrolling"

# Disable the over-the-top focus ring animation
# Reduces visual distraction when text fields have focus
dw NSGlobalDomain NSUseAnimatedFocusRing -bool false

# Increase window resize speed for Cocoa applications
# Lower value = faster resize (0.001 is nearly instant)
dw NSGlobalDomain NSWindowResizeTime -float 0.001

# Expand save panel by default (both old and new API)
dw NSGlobalDomain NSNavPanelExpandedStateForSaveMode -bool true
dw NSGlobalDomain NSNavPanelExpandedStateForSaveMode2 -bool true

# Expand print panel by default (both old and new API)
dw NSGlobalDomain PMPrintingExpandedStateForPrint -bool true
dw NSGlobalDomain PMPrintingExpandedStateForPrint2 -bool true

# Save to disk (not to iCloud) by default
dw NSGlobalDomain NSDocumentSaveNewDocumentsToCloud -bool false

# Automatically quit printer app once the print jobs complete
dw com.apple.print.PrintingPrefs "Quit When Finished" -bool true

# Disable the "Are you sure you want to open this application?" dialog
# Disables quarantine warnings for downloaded applications
dw com.apple.LaunchServices LSQuarantine -bool false

# Reset Launch Services to clear duplicate "Open With" entries
# [FIXED: was `systemextensionsctl reset`, which resets SYSTEM EXTENSIONS
#  (security/endpoint tools) — not Launch Services. Restored lsregister.]
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "${LSREGISTER}" ]]; then
	"${LSREGISTER}" -kill -r -domain local -domain system -domain user 2>/dev/null || true
fi

# Display ASCII control characters using caret notation in standard text views
# e.g. Control+C shows as ^C instead of non-printable character
dw NSGlobalDomain NSTextShowsControlCharacters -bool true

# Disable Resume system-wide (don't restore windows on relaunch)
# [MODIFIED: System Preferences → System Settings path changed in Sequoia]
dw com.apple.systempreferences NSQuitAlwaysKeepsWindows -bool false

# Don't restore windows at login either ("Reopen windows when logging back in")
# [NEW: complements NSQuitAlwaysKeepsWindows; default unchecked]
dw com.apple.loginwindow TALLogoutSavesState -bool false

# Disable automatic termination of inactive apps
# Keeps apps in memory rather than suspending them
dw NSGlobalDomain NSDisableAutomaticTermination -bool true

# Disable the crash reporter dialog
# Set to 'prompt' to restore normal crash reporting
dw com.apple.CrashReporter DialogType -string "none"

# Set Help Viewer windows to non-floating mode
dw com.apple.helpviewer DevMode -bool true

# Reveal IP address, hostname, OS version when clicking clock in login window
# [NOTE: May require Full Disk Access on modern macOS]
sudo defaults write /Library/Preferences/com.apple.loginwindow AdminHostInfo HostName 2>/dev/null || true

# Auto-hide menu bar (true=enable autohide, false=don't autohide)
# [MODIFIED: Original commented version was inverted logic]
# [MODIFIED: notch — the menu bar stays visible on Apple Silicon; no auto-hide]
dw NSGlobalDomain _HIHideMenuBar -bool false

# Disable automatic capitalization (annoying when typing code)
dw NSGlobalDomain NSAutomaticCapitalizationEnabled -bool false

# Disable smart dashes (annoying when typing code)
dw NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false

# Disable automatic period substitution (annoying when typing code)
dw NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled -bool false

# Disable smart quotes (annoying when typing code)
dw NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false

# Disable auto-correct
dw NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false

###############################################################################
# Privacy: Apple Intelligence, Siri & ads (Sequoia 15+)                       #
###############################################################################

# Apple Intelligence
# [FIXED: removed bogus `com.apple.AppleIntelligence CoreSettings` key — there
#  is no stable documented defaults key for Apple Intelligence. The reliable
#  opt-out is System Settings → Apple Intelligence & Siri, or Screen Time →
#  Intelligence & Siri restrictions. The Siri keys below ARE documented.]

# Disable Siri
dw com.apple.assistant.support "Assistant Enabled" -bool false
dw com.apple.Siri StatusMenuVisible -bool false
dw com.apple.Siri UserHasDeclinedEnable -bool true

# Disable personalized Apple advertising
# [NEW: System Settings → Privacy & Security → Apple Advertising]
dw com.apple.AdLib allowApplePersonalizedAdvertising -bool false

###############################################################################
# Trackpad, mouse, keyboard, Bluetooth accessories, and input              #
###############################################################################

# Enable tap to click for this user and for the login screen
# [MODIFIED: added com.apple.AppleMultitouchTrackpad — the Bluetooth domain
#  only covers external trackpads; the built-in one uses its own domain]
dw com.apple.AppleMultitouchTrackpad Clicking -bool true
dw com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true
dwc NSGlobalDomain com.apple.mouse.tapBehavior -int 1
dw NSGlobalDomain com.apple.mouse.tapBehavior -int 1

# Map bottom right corner to right-click
dw com.apple.driver.AppleBluetoothMultitouch.trackpad TrackpadCornerSecondaryClick -int 2
dw com.apple.driver.AppleBluetoothMultitouch.trackpad TrackpadRightClick -bool true
dwc NSGlobalDomain com.apple.trackpad.trackpadCornerClickBehavior -int 1
dwc NSGlobalDomain com.apple.trackpad.enableSecondaryClick -bool true

# Disable "natural" (Lion-style) scrolling - use traditional direction
dw NSGlobalDomain com.apple.swipescrolldirection -bool false

# Increase sound quality for Bluetooth headphones/headsets
# Forces a higher minimum bitpool for A2DP audio
dw com.apple.BluetoothAudioAgent "Apple Bitpool Min (editable)" -int 40

# Enable full keyboard access for all controls (e.g. Tab in modal dialogs)
# Mode 3 = Full keyboard access with Tab and arrows
dw NSGlobalDomain AppleKeyboardUIMode -int 3

# Use scroll gesture with Ctrl modifier key to zoom
dw com.apple.universalaccess closeViewScrollWheelToggle -bool true
dw com.apple.universalaccess HIDScrollZoomModifierMask -int 262144
dw com.apple.universalaccess closeViewZoomFollowsFocus -bool true

# Disable press-and-hold for keys in favor of key repeat
dw NSGlobalDomain ApplePressAndHoldEnabled -bool false

# Set blazingly fast keyboard repeat rate (1=fastest, 2=default)
dw NSGlobalDomain KeyRepeat -int 1
dw NSGlobalDomain InitialKeyRepeat -int 12

# Set language and text formats
dw NSGlobalDomain AppleLanguages -array "en-US" "es"
dw NSGlobalDomain AppleLocale -string "en_US"
dw NSGlobalDomain AppleMeasurementUnits -string "Centimeters"
dw NSGlobalDomain AppleTemperatureUnit -string "Celsius"
dw NSGlobalDomain AppleICUForce24HourTime -bool true
dw NSGlobalDomain AppleMetricUnits -bool true

# Show language menu in top right corner of boot screen
# [NOTE: May require Full Disk Access on modern macOS]
sudo defaults write /Library/Preferences/com.apple.loginwindow showInputMenu -bool true 2>/dev/null || true

# Set timezone (see sudo systemsetup -listtimezones for other values)
# [FIXED: Added error suppression - systemsetup may fail with -99 on modern macOS]
sudo systemsetup -settimezone "America/La_Paz" > /dev/null 2>&1 || true

###############################################################################
# Energy saving                                                               #
###############################################################################

# Enable lid wakeup (wake when opening MacBook)
try_priv sudo pmset -a lidwake 1

# Sleep the display after 15 minutes
try_priv sudo pmset -a displaysleep 15

# Disable machine sleep while charging (0=never sleep on AC)
try_priv sudo pmset -c sleep 0

# Set machine sleep to 5 minutes on battery
try_priv sudo pmset -b sleep 5

# Restart automatically if the computer freezes (legacy systemsetup key)
try_priv sudo systemsetup -setrestartfreeze on

# Never go into computer sleep mode (legacy; may be unsupported on arm64)
try_priv sudo systemsetup -setcomputersleep Off

if [[ "${ARCH}" == "arm64" ]]; then
	# Apple Silicon: hibernatemode is fixed at 3, and standbydelay/autorestart
	# do not exist — power-loss restart is automatic and there is no
	# standby-delay knob. Writing them exits 1, so they are skipped here.
	echo "  (arm64: hibernatemode/standbydelay/autorestart not settable)" >&2
else
	# Restart automatically on power loss
	try_priv sudo pmset -a autorestart 1
	# Set standby delay to 24 hours (default is 1 hour)
	try_priv sudo pmset -a standbydelay 86400
	# Hibernation mode 0 = disable hibernation (faster sleep)
	try_priv sudo pmset -a hibernatemode 0
fi

###############################################################################
# Screen                                                                      #
###############################################################################

# Require password immediately after sleep or screen saver begins
dw com.apple.screensaver askForPassword -int 1
dw com.apple.screensaver askForPasswordDelay -int 0

# Save screenshots to the desktop
dw com.apple.screencapture location -string "${HOME}/Desktop"

# Save screenshots in PNG format (BMP/GIF/JPG/PDF/TIFF also available)
dw com.apple.screencapture type -string "png"

# Disable shadow in screenshots (for cleaner captures)
dw com.apple.screencapture disable-shadow -bool true

# Skip the floating thumbnail after taking a screenshot
# [NEW: saves the ~5s wait before the file lands on disk]
dw com.apple.screencapture show-thumbnail -bool false

# Enable subpixel font rendering on non-Apple LCDs
# [MODIFIED: Simplified - removed duplicate CGFontRenderingFontSmoothingDisabled]
dw NSGlobalDomain AppleFontSmoothing -int 1

###############################################################################
# Window Manager & Stage Manager (Sequoia 15+)                               #
###############################################################################

# Disable Stage Manager (default is already off; set explicitly for reproducibility)
dw com.apple.WindowManager GloballyEnabled -bool false

# Don't hide all windows when clicking on the wallpaper
# [NEW: Sonoma+ default is "Always"; false = only in Stage Manager]
dw com.apple.WindowManager EnableStandardClickToShowDesktop -bool false

# Remove the gaps around tiled windows (Sequoia window tiling)
dw com.apple.WindowManager EnableTiledWindowMargins -bool false

# Sequoia window tiling gestures — uncomment to disable:
# defaults write com.apple.WindowManager EnableTilingByEdgeDrag -bool false       # drag window to screen edge
# defaults write com.apple.WindowManager EnableTopTilingByEdgeDrag -bool false    # drag window to menu bar to fill
# defaults write com.apple.WindowManager EnableTilingOptionAccelerator -bool false # hold Option while dragging

###############################################################################
# Control Center & menu bar                                                   #
###############################################################################

# Show battery percentage in the menu bar
# [NEW: -currentHost required; 18=show icon, 24=hide icon]
dwc com.apple.controlcenter BatteryShowPercentage -bool true
dwc com.apple.controlcenter "NSStatusItem Visible Sound" -int 18

# Tighten menu bar item spacing (useful on notched Macs) — uncomment to enable:
# defaults -currentHost write -globalDomain NSStatusItemSpacing -int 6
# defaults -currentHost write -globalDomain NSStatusItemSelectionPadding -int 6

###############################################################################
# Finder                                                                      #
###############################################################################

# Finder: allow quitting via Cmd+Q (also hides desktop icons)
dw com.apple.finder QuitMenuItem -bool true

# Set Desktop as default location for new Finder windows
dw com.apple.finder NewWindowTarget -string "PfDe"
dw com.apple.finder NewWindowTargetPath -string "file://${HOME}/Desktop/"

# Show icons for hard drives, servers, and removable media on desktop
dw com.apple.finder ShowExternalHardDrivesOnDesktop -bool true
dw com.apple.finder ShowHardDrivesOnDesktop -bool true
dw com.apple.finder ShowMountedServersOnDesktop -bool true
dw com.apple.finder ShowRemovableMediaOnDesktop -bool true

# Finder: show hidden files by default
dw com.apple.finder AppleShowAllFiles -bool true

# Finder: show all filename extensions
dw NSGlobalDomain AppleShowAllExtensions -bool true

# Finder: show status bar
dw com.apple.finder ShowStatusBar -bool true

# Finder: show path bar (breadcrumb navigation at bottom)
dw com.apple.finder ShowPathbar -bool true

# Display full POSIX path as Finder window title
dw com.apple.finder _FXShowPosixPathInTitle -bool true

# Keep folders on top when sorting by name
# [MODIFIED: Use defaults delete instead of commented false - ensures clean state]
defaults delete com.apple.finder "_FXSortFoldersFirst" 2>/dev/null || true

# Finder keyboard shortcuts for tab navigation and window merging
dw com.apple.Finder NSUserKeyEquivalents -dict-add "Show Next Tab"       "@~\U2192"
dw com.apple.Finder NSUserKeyEquivalents -dict-add "Show Previous Tab"   "@~\U2190"
# [MODIFIED: Fixed duplicate and moved here from line ~460]
dw com.apple.Finder NSUserKeyEquivalents -dict-add "Merge All Windows" "@\$M"

# When performing a search, search the current folder by default
dw com.apple.finder FXDefaultSearchScope -string "SCcf"

# Disable the warning when changing a file extension
dw com.apple.finder FXEnableExtensionChangeWarning -bool false

# Auto-remove items from the Trash after 30 days — uncomment to enable:
# defaults write com.apple.finder FXRemoveOldTrashItems -bool true

# Enable spring loading for directories (reveal contents on drag)
dw NSGlobalDomain com.apple.springing.enabled -bool true

# Remove the spring loading delay for directories
dw NSGlobalDomain com.apple.springing.delay -float 0

# Avoid creating .DS_Store files on network or USB volumes
dw com.apple.desktopservices DSDontWriteNetworkStores -bool true
dw com.apple.desktopservices DSDontWriteUSBStores -bool true

# Disable disk image verification
dw com.apple.frameworks.diskimages skip-verify -bool true
dw com.apple.frameworks.diskimages skip-verify-locked -bool true
dw com.apple.frameworks.diskimages skip-verify-remote -bool true

# Automatically open new Finder window when a volume is mounted
dw com.apple.frameworks.diskimages auto-open-ro-root -bool true
dw com.apple.frameworks.diskimages auto-open-rw-root -bool true
dw com.apple.finder OpenWindowForNewRemovableDisk -bool true

# Show item info near icons on desktop and icon views
# [MODIFIED: Added error suppression for PlistBuddy commands]
/usr/libexec/PlistBuddy -c "Set :DesktopViewSettings:IconViewSettings:showItemInfo true" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :FK_StandardViewSettings:IconViewSettings:showItemInfo true" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :StandardViewSettings:IconViewSettings:showItemInfo true" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true

# Show item info to the right of the icons (not below)
/usr/libexec/PlistBuddy -c "Set DesktopViewSettings:IconViewSettings:labelOnBottom false" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true

# Enable snap-to-grid for icons
/usr/libexec/PlistBuddy -c "Set :DesktopViewSettings:IconViewSettings:arrangeBy grid" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :FK_StandardViewSettings:IconViewSettings:arrangeBy grid" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :StandardViewSettings:IconViewSettings:arrangeBy grid" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true

# Increase grid spacing for icons (100 is larger spacing)
/usr/libexec/PlistBuddy -c "Set :DesktopViewSettings:IconViewSettings:gridSpacing 100" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :FK_StandardViewSettings:IconViewSettings:gridSpacing 100" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :StandardViewSettings:IconViewSettings:gridSpacing 100" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true

# Increase the size of icons on desktop and icon views (80=pixels)
/usr/libexec/PlistBuddy -c "Set :DesktopViewSettings:IconViewSettings:iconSize 80" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :FK_StandardViewSettings:IconViewSettings:iconSize 80" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :StandardViewSettings:IconViewSettings:iconSize 80" ~/Library/Preferences/com.apple.finder.plist 2>/dev/null || true

# Use list view in all Finder windows (Nlsv=list, icnv=icon, clmv=column, glyv=grid)
dw com.apple.finder FXPreferredViewStyle -string "Nlsv"

# Disable the warning before emptying the Trash
dw com.apple.finder WarnOnEmptyTrash -bool false

# Enable AirDrop over Ethernet and on unsupported Macs
dw com.apple.NetworkBrowser BrowseAllInterfaces -bool true

# Show the ~/Library folder (hidden by default since Lion)
# [NEW: chflags alone can fail if FinderInfo xattr carries the hidden bit]
chflags nohidden ~/Library 2>/dev/null || true
xattr -d com.apple.FinderInfo ~/Library 2>/dev/null || true

# Show the /Volumes folder in Finder
# [NOTE: May fail on modern macOS with SIP]
sudo chflags nohidden /Volumes 2>/dev/null || true

# Expand File Info panes: General, Open with, and Sharing & Permissions
dw com.apple.finder FXInfoPanesExpanded -dict \
	General -bool true \
	OpenWith -bool true \
	Privileges -bool true

###############################################################################
# Dock, Dashboard, and hot corners                                            #
###############################################################################

# Enable highlight hover effect for grid view of stacks
dw com.apple.dock mouse-over-hilite-stack -bool true

# Set icon size of Dock items to 36 pixels
dw com.apple.dock tilesize -int 36

# Change minimize/maximize window effect (scale/genie)
dw com.apple.dock mineffect -string "scale"

# Minimize windows into their application's icon
dw com.apple.dock minimize-to-application -bool true

# Enable spring loading for all Dock items
dw com.apple.dock enable-spring-load-actions-on-all-items -bool true

# Show indicator lights for open applications in Dock
dw com.apple.dock show-process-indicators -bool true

# Don't animate opening applications from Dock
dw com.apple.dock launchanim -bool false

# Speed up Mission Control animations (lower=faster)
dw com.apple.dock expose-animation-duration -float 0.1

# Don't group windows by application in Mission Control
dw com.apple.dock expose-group-by-app -bool false

# Dashboard was removed in macOS 10.15; `dashboard-in-overlay` no longer has
# any effect and the key is not written here.

# Don't automatically rearrange Spaces based on most recent use
dw com.apple.dock mru-spaces -bool false

# Remove the auto-hiding Dock delay
dw com.apple.dock autohide-delay -float 0

# Remove the animation when hiding/showing the Dock
dw com.apple.dock autohide-time-modifier -float 0.4

# Automatically hide and show the Dock
dw com.apple.dock autohide -bool true

# Make Dock icons of hidden applications translucent
dw com.apple.dock showhidden -bool true

# Don't show recent applications in Dock
dw com.apple.dock show-recents -bool false

# Launchpad was removed in macOS 26 (replaced by the Applications UI), so there
# is no ResetLaunchPad key to write anymore. Left as a note so a future port
# does not reintroduce the dead write.

# Disable system-wide symbolichotkeys that conflict with custom shortcuts
# [MODIFIED: Consolidated all hotkey disables into one section]
# Disable Ctrl+Space for "Select the previous input source"
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 60 '<dict><key>enabled</key><false/></dict>'
# Disable Ctrl+Option+Space for "Select next source in input menu"
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 61 '<dict><key>enabled</key><false/></dict>'
# Disable Cmd+Space for "Show Spotlight search"
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 64 '<dict><key>enabled</key><false/></dict>'
# Disable Option+Cmd+Space for "Show Finder search window"
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 65 '<dict><key>enabled</key><false/></dict>'
# Disable Ctrl+Up for "Mission Control"
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 32 '<dict><key>enabled</key><false/></dict>'
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 34 '<dict><key>enabled</key><false/></dict>'
# Disable Ctrl+Left for "Mission Control: Move left a space"
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 79 '<dict><key>enabled</key><false/></dict>'
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 80 '<dict><key>enabled</key><false/></dict>'
# Disable Ctrl+Right for "Mission Control: Move right a space"
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 81 '<dict><key>enabled</key><false/></dict>'
dw com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add 82 '<dict><key>enabled</key><false/></dict>'

# Enable Text to Speech and set Option+Space as hotkey (2097=Option+Space)
dw com.apple.speech.synthesis.general.prefs SpokenUIUseSpeakingHotKeyFlag -bool true
dw com.apple.speech.synthesis.general.prefs SpokenUIUseSpeakingHotKeyCombo -int 2097

# Hot corners (0=no-op, 2=Mission Control, 3=App Windows, 4=Desktop, 5=Screen Saver, 6=Disable SD, 7=Dashboard, 10=Sleep, 11=Launchpad, 12=Notification Center, 13=Lock Screen)
# Top left → Desktop
dw com.apple.dock wvous-tl-corner -int 4
dw com.apple.dock wvous-tl-modifier -int 0
# Top right → Mission Control
dw com.apple.dock wvous-tr-corner -int 2
dw com.apple.dock wvous-tr-modifier -int 0
# Bottom left → Notification Center
dw com.apple.dock wvous-bl-corner -int 12
dw com.apple.dock wvous-bl-modifier -int 0
# Bottom right → Show application windows
dw com.apple.dock wvous-br-corner -int 3
dw com.apple.dock wvous-br-modifier -int 0

###############################################################################
# Safari & WebKit                                                             #
###############################################################################

# Privacy: don't send search queries to Apple
dw com.apple.Safari UniversalSearchEnabled -bool false
dw com.apple.Safari SuppressSearchSuggestions -bool true

# Press Tab to highlight each item on a web page
dw com.apple.Safari WebKitTabToLinksPreferenceKey -bool true
dw com.apple.Safari com.apple.Safari.ContentPageGroupIdentifier.WebKit2TabsToLinks -bool true

# Show the full URL in the address bar
dw com.apple.Safari ShowFullURLInSmartSearchField -bool true

# Set Safari's home page to about:blank for faster loading
dw com.apple.Safari HomePage -string "about:blank"

# Prevent Safari from opening 'safe' files automatically after downloading
dw com.apple.Safari AutoOpenSafeDownloads -bool false

# Allow hitting Backspace to go to previous page in history
dw com.apple.Safari com.apple.Safari.ContentPageGroupIdentifier.WebKit2BackspaceKeyNavigationEnabled -bool true

# Hide Safari's bookmarks bar by default
dw com.apple.Safari ShowFavoritesBar -bool false

# Hide Safari's sidebar in Top Sites
dw com.apple.Safari ShowSidebarInTopSites -bool false

# Disable Safari's thumbnail cache for History and Top Sites
dw com.apple.Safari DebugSnapshotsUpdatePolicy -int 2

# Enable Safari's debug menu
dw com.apple.Safari IncludeInternalDebugMenu -bool true

# Make Safari's search banners default to Contains instead of Starts With
dw com.apple.Safari FindOnPageMatchesWordStartsOnly -bool false

# Remove useless icons from Safari's bookmarks bar
dw com.apple.Safari ProxiesInBookmarksBar "()"

# Enable the Develop menu and Web Inspector in Safari
dw com.apple.Safari IncludeDevelopMenu -bool true
dw com.apple.Safari WebKitDeveloperExtrasEnabledPreferenceKey -bool true
dw com.apple.Safari com.apple.Safari.ContentPageGroupIdentifier.WebKit2DeveloperExtrasEnabled -bool true

# Add Web Inspector to context menu for all apps
dw NSGlobalDomain WebKitDeveloperExtras -bool true

# Enable continuous spellchecking in Safari
dw com.apple.Safari WebContinuousSpellCheckingEnabled -bool true
# Disable auto-correct in Safari
dw com.apple.Safari WebAutomaticSpellingCorrectionEnabled -bool false

# Disable Safari AutoFill
dw com.apple.Safari AutoFillFromAddressBook -bool false
dw com.apple.Safari AutoFillPasswords -bool false
dw com.apple.Safari AutoFillCreditCardData -bool false
dw com.apple.Safari AutoFillMiscellaneousForms -bool false

# Warn about fraudulent websites
dw com.apple.Safari WarnAboutFraudulentWebsites -bool true

# Enable "Do Not Track"
dw com.apple.Safari SendDoNotTrackHTTPHeader -bool true

# Update Safari extensions automatically
dw com.apple.Safari InstallExtensionUpdatesAutomatically -bool true

###############################################################################
# Mail                                                                        #
###############################################################################

# Disable send and reply animations in Mail.app
dw com.apple.mail DisableReplyAnimations -bool true
dw com.apple.mail DisableSendAnimations -bool true

# Copy email addresses as foo@example.com instead of Foo Bar <foo@example.com>
dw com.apple.mail AddressesIncludeNameOnPasteboard -bool false

# Add Cmd+Enter to send an email in Mail.app
dw com.apple.mail NSUserKeyEquivalents -dict-add "Send" "@\U21a9"

# Display emails in threaded mode, sorted by date (oldest at top)
dw com.apple.mail DraftsViewerAttributes -dict-add "DisplayInThreadedMode" -string "yes"
dw com.apple.mail DraftsViewerAttributes -dict-add "SortedDescending" -string "yes"
dw com.apple.mail DraftsViewerAttributes -dict-add "SortOrder" -string "received-date"

# Disable inline attachments (just show the icons)
dw com.apple.mail DisableInlineAttachmentViewing -bool true

# Disable automatic spell checking
dw com.apple.mail SpellCheckingBehavior -string "NoSpellCheckingEnabled"

###############################################################################
# Spotlight                                                                   #
###############################################################################

# Spotlight volume exclusions are per-volume on modern macOS (mdutil -i off
# /Volumes/<name>); the old /Volumes/.Spotlight-V100/VolumeConfiguration plist
# no longer exists, so that write is gone.

# Change indexing order and disable some search results for privacy
dw com.apple.spotlight orderedItems -array \
	'{"enabled" = 1;"name" = "APPLICATIONS";}' \
	'{"enabled" = 1;"name" = "SYSTEM_PREFS";}' \
	'{"enabled" = 1;"name" = "DIRECTORIES";}' \
	'{"enabled" = 1;"name" = "PDF";}' \
	'{"enabled" = 1;"name" = "FONTS";}' \
	'{"enabled" = 0;"name" = "DOCUMENTS";}' \
	'{"enabled" = 0;"name" = "MESSAGES";}' \
	'{"enabled" = 0;"name" = "CONTACT";}' \
	'{"enabled" = 0;"name" = "EVENT_TODO";}' \
	'{"enabled" = 0;"name" = "IMAGES";}' \
	'{"enabled" = 0;"name" = "BOOKMARKS";}' \
	'{"enabled" = 0;"name" = "MUSIC";}' \
	'{"enabled" = 0;"name" = "MOVIES";}' \
	'{"enabled" = 0;"name" = "PRESENTATIONS";}' \
	'{"enabled" = 0;"name" = "SPREADSHEETS";}' \
	'{"enabled" = 0;"name" = "SOURCE";}' \
	'{"enabled" = 0;"name" = "MENU_DEFINITION";}' \
	'{"enabled" = 0;"name" = "MENU_OTHER";}' \
	'{"enabled" = 0;"name" = "MENU_CONVERSION";}' \
	'{"enabled" = 0;"name" = "MENU_EXPRESSION";}' \
	'{"enabled" = 0;"name" = "MENU_WEBSEARCH";}' \
	'{"enabled" = 0;"name" = "MENU_SPOTLIGHT_SUGGESTIONS";}'

# Spotlight indexing strategy: build the index once, then disable the live
# updater to save CPU. The existing index is PRESERVED and remains searchable
# by Alfred/mdfind; only the background file-watcher is paused.
#
# This script turns indexing ON and triggers a full rebuild. Leave it ON until
# `mdutil -s /System/Volumes/Data` no longer reports active indexing, then
# disable manually:
#   sudo mdutil -i off /System/Volumes/Data
#
# To refresh the index later (e.g., after installing new apps):
#   sudo mdutil -i on /System/Volumes/Data
#   # wait for indexing to finish, then:
#   sudo mdutil -i off /System/Volumes/Data
#
# Do NOT use `killall mds` — it can corrupt the index and trigger reindex storms.
# Do NOT use `mdutil -E` to disable — that ERASES the index.
# Do NOT use `mdutil -X` — it disables searching too (Alfred breaks).
sudo mdutil -i on /System/Volumes/Data 2>/dev/null || true
# Reindexing drops and rebuilds the whole index and can run for hours, so it is
# opt-in: SPOTLIGHT_REINDEX=1 ./macos.sh
if [[ "${SPOTLIGHT_REINDEX:-0}" == "1" ]]; then
	sudo mdutil -E /System/Volumes/Data 2>/dev/null || true
fi

###############################################################################
# Terminal & iTerm 2                                                          #
###############################################################################

# Only use UTF-8 in Terminal.app (4=UTF-8)
dw com.apple.terminal StringEncodings -array 4

# Enable Secure Keyboard Entry in Terminal.app
# Prevents other apps from intercepting keystrokes
dw com.apple.terminal SecureKeyboardEntry -bool true

# Disable the annoying line marks (decorative marks at line ends)
dw com.apple.Terminal ShowLineMarks -int 0

# Don't display prompt when quitting iTerm
dw com.googlecode.iterm2 PromptOnQuit -bool false

###############################################################################
# Time Machine                                                                #
###############################################################################

# Prevent Time Machine from prompting to use new hard drives as backup volume
dw com.apple.TimeMachine DoNotOfferNewDisksForBackup -bool true

# Disable local Time Machine snapshots
# [NOTE: disablelocal verb removed in modern macOS (Monterey+). No equivalent command exists.
# Local APFS snapshots are now system-managed and cannot be disabled via tmutil.
# The DoNotOfferNewDisksForBackup preference above handles the UI behavior instead.]
# Keeping this commented as a reminder:
# hash tmutil &> /dev/null && sudo tmutil disablelocal 2>/dev/null || true

###############################################################################
# Activity Monitor                                                            #
###############################################################################

# Show the main window when launching Activity Monitor
dw com.apple.ActivityMonitor OpenMainWindow -bool true

# Visualize CPU usage in the Activity Monitor Dock icon
dw com.apple.ActivityMonitor IconType -int 0

# Show all processes in Activity Monitor (not just user processes)
dw com.apple.ActivityMonitor ShowCategory -int 0

# Sort Activity Monitor results by CPU usage
dw com.apple.ActivityMonitor SortColumn -string "CPUUsage"
dw com.apple.ActivityMonitor SortDirection -int 0
dw com.apple.ActivityMonitor UpdatePeriod -int 8

###############################################################################
# TextEdit, Disk Utility, QuickTime                                           #
###############################################################################

# Use plain text mode for new TextEdit documents
dw com.apple.TextEdit RichText -int 0
# Open and save files as UTF-8 in TextEdit
dw com.apple.TextEdit PlainTextEncoding -int 4
dw com.apple.TextEdit PlainTextEncodingForWrite -int 4

# Enable Disk Utility debug menu and advanced imaging options
dw com.apple.DiskUtility DUDebugMenuEnabled -bool true
dw com.apple.DiskUtility advanced-image-options -bool true

# Auto-play videos when opened with QuickTime Player
dw com.apple.QuickTimePlayerX MGPlayMovieOnOpen -bool true

###############################################################################
# Mac App Store                                                               #
###############################################################################

# Enable WebKit Developer Tools in Mac App Store
dw com.apple.appstore WebKitDeveloperExtras -bool true

# Enable Debug Menu in Mac App Store
dw com.apple.appstore ShowDebugMenu -bool true

# Enable automatic update check
dw com.apple.SoftwareUpdate AutomaticCheckEnabled -bool true

# Check for software updates daily (not just weekly)
dw com.apple.SoftwareUpdate ScheduleFrequency -int 1

# Download newly available updates in background
dw com.apple.SoftwareUpdate AutomaticDownload -int 1

# Install System data files and security updates automatically
dw com.apple.SoftwareUpdate CriticalUpdateInstall -int 1

# Automatically download apps purchased on other Macs
dw com.apple.SoftwareUpdate ConfigDataInstall -int 1

# Turn on app auto-update
dw com.apple.commerce AutoUpdate -bool true

# Allow the App Store to reboot machine on macOS updates
dw com.apple.commerce AutoUpdateRestartRequired -bool true

###############################################################################
# Photos                                                                      #
###############################################################################

# Prevent Photos from opening automatically when devices are plugged in
dwc com.apple.ImageCapture disableHotPlug -bool true

###############################################################################
# Messages                                                                    #
###############################################################################

# Disable automatic emoji substitution in messages
dw com.apple.messageshelper.MessageController SOInputLineSettings -dict-add "automaticEmojiSubstitutionEnablediMessage" -bool false

# Disable smart quotes in messages (annoying for code sharing)
dw com.apple.messageshelper.MessageController SOInputLineSettings -dict-add "automaticQuoteSubstitutionEnabled" -bool false

# Disable continuous spell checking in messages
dw com.apple.messageshelper.MessageController SOInputLineSettings -dict-add "continuousSpellCheckingEnabled" -bool false

###############################################################################
# Google Chrome & Google Chrome Canary                                        #
###############################################################################

# Disable the sensitive backswipe on trackpads
dw com.google.Chrome AppleEnableSwipeNavigateWithScrolls -bool false
dw com.google.Chrome.canary AppleEnableSwipeNavigateWithScrolls -bool false

# Disable the sensitive backswipe on Magic Mouse
dw com.google.Chrome AppleEnableMouseSwipeNavigateWithScrolls -bool false
dw com.google.Chrome.canary AppleEnableMouseSwipeNavigateWithScrolls -bool false

# Use the system-native print preview dialog
dw com.google.Chrome DisablePrintPreview -bool true
dw com.google.Chrome.canary DisablePrintPreview -bool true

# Expand the print dialog by default
dw com.google.Chrome PMPrintingExpandedStateForPrint2 -bool true
dw com.google.Chrome.canary PMPrintingExpandedStateForPrint2 -bool true

###############################################################################
# Opera & Opera Developer                                                     #
###############################################################################

# Expand the print dialog by default
dw com.operasoftware.Opera PMPrintingExpandedStateForPrint2 -bool true
dw com.operasoftware.OperaDeveloper PMPrintingExpandedStateForPrint2 -bool true

###############################################################################
# Remote login (SSH)                                                          #
###############################################################################

# Remote Login (System Settings → General → Sharing). launchctl rather than
# `systemsetup -setremotelogin`, which demands Full Disk Access. Re-runs are
# harmless: enable rewrites the override; bootstrap is suppressed if loaded.
sudo launchctl enable system/com.openssh.sshd
sudo launchctl bootstrap system /System/Library/LaunchDaemons/ssh.plist 2>/dev/null || true

###############################################################################
# Optional: Touch ID for sudo (survives macOS updates)                        #
###############################################################################

# /etc/pam.d/sudo_local is included by /etc/pam.d/sudo and survives macOS
# updates (unlike editing /etc/pam.d/sudo). Opt-in:
#   ENABLE_TOUCHID_SUDO=1 ./macos.sh
if [[ "${ENABLE_TOUCHID_SUDO:-0}" == "1" ]]; then
	if ! sudo grep -q "pam_tid.so" /etc/pam.d/sudo_local 2>/dev/null; then
		echo "auth       sufficient     pam_tid.so" | sudo tee /etc/pam.d/sudo_local >/dev/null
	fi
fi

###############################################################################
# Kill affected applications                                                  #
###############################################################################

# Restart affected applications to apply changes
# [MODIFIED: Removed deprecated apps (Twitter, Tweetbot, GPGMail, SizeUp, Spectacle, Transmission)]
# [MODIFIED: Added error suppression with || true for each killall]
# [MODIFIED: Added ControlCenter for menu bar changes]
for app in "Activity Monitor" \
	"Calendar" \
	"cfprefsd" \
	"Contacts" \
	"ControlCenter" \
	"Dock" \
	"Finder" \
	"Google Chrome Canary" \
	"Google Chrome" \
	"Mail" \
	"Messages" \
	"Opera" \
	"Photos" \
	"Safari" \
	"SystemUIServer" \
	"Terminal" \
	"TextEdit"; do
	killall "${app}" &> /dev/null || true
done

if [[ -n "${SKIPPED_DOMAINS}" ]]; then
	echo "" >&2
	echo "Skipped — the OS blocks CLI writes to these preference domains." >&2
	echo "Change them in the app, or grant Full Disk Access to your terminal:" >&2
	for domain in ${SKIPPED_DOMAINS}; do
		echo "  - ${domain}" >&2
	done
fi

echo "Done. Note that some of these changes require a logout/restart to take effect."
