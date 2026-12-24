#!/bin/zsh
# timer.sh · the background timer for renew.sh, as a launchd agent of this user.
#
# use:  tools/timer.sh on       start the timer (also after the repo folder moves)
#       tools/timer.sh off      stop the timer and remove its file
#       tools/timer.sh status   show the timer and the last log lines
#
# The timer runs renew.sh at login and every 6 hours. renew.sh does nothing
# until the signing has less than 3 days left. No sudo.
#
# macOS does not let a background job read ~/Documents. So "on" copies app/, LICENSES/,
# tools/ and VERSION to a folder in ~/Library, and the timer builds from that copy.
# After a code change, run "tools/timer.sh on" again to renew the copy.

set -u
LABEL="local.watchusglow.renew"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
REPO="${0:A:h:h}"
LOG="$HOME/Library/Logs/watchusglow-renew.log"
COPY="$HOME/Library/Application Support/watchusglow-renew"
DOMAIN="gui/$(id -u)"

case "${1:-status}" in
  on)
    mkdir -p "${PLIST:h}" "$COPY"
    rsync -a --delete --exclude '.DS_Store' --exclude 'xcuserdata' "$REPO/app" "$REPO/tools" "$REPO/LICENSES" "$REPO/VERSION" "$COPY/" || exit 1
    cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>/bin/zsh</string><string>$COPY/tools/renew.sh</string></array>
  <key>RunAtLoad</key><true/>
  <key>StartInterval</key><integer>21600</integer>
  <key>ProcessType</key><string>Background</string>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/watchusglow-renew.out</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/watchusglow-renew.out</string>
</dict>
</plist>
EOF
    launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null
    # bootout can return before the job is gone. Try 3 times.
    for i in 1 2 3; do
      launchctl bootstrap "$DOMAIN" "$PLIST" 2>/dev/null && { print "on"; exit 0 }
      sleep 1
    done
    print "FAILED · bootstrap"; exit 1
    ;;
  off)
    launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null
    [[ -f "$PLIST" ]] && rm -f "$HOME/Library/LaunchAgents/local.watchusglow.renew.plist"
    print "off"
    ;;
  status)
    launchctl print "$DOMAIN/$LABEL" 2>/dev/null | grep -E "state =|last exit code|runs =" || print "off"
    [[ -f "$LOG" ]] && tail -5 "$LOG"
    ;;
  *) print "use: timer.sh on | off | status"; exit 2 ;;
esac
