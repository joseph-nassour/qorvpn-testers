#!/bin/bash
# Plain screenshots of Qor VPN in light and dark mode (no AI agent). Usage: shots.sh app.apk outdir
set -u
APK=$1; OUT=$2; PKG=com.qorvane.qorvpn.dev; mkdir -p "$OUT"
adb install -r -g "$APK" >/dev/null
adb shell settings put global hide_error_dialogs 1
sleep 60   # let the emulator settle so the launcher does not freeze mid-run
tapText() { # tap the centre of the first node whose text or content-desc contains $1
  for i in 1 2 3 4 5 6 7 8; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1
    B=$(python3 - "$1" <<'PY'
import sys,re
t=sys.argv[1]; x=open('/tmp/ui.xml',encoding='utf-8').read()
for m in re.finditer(r'<node [^>]*>',x):
    n=m.group(0)
    if t in (re.search(r'text="([^"]*)"',n).group(1)+'|'+re.search(r'content-desc="([^"]*)"',n).group(1)):
        a=list(map(int,re.findall(r'\d+',re.search(r'bounds="([^"]*)"',n).group(1))))
        print((a[0]+a[2])//2,(a[1]+a[3])//2); break
PY
)
    [ -n "$B" ] && { adb shell input tap $B; return 0; }; sleep 1
  done; echo "not found: $1"; return 1; }
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }
clear_anr() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1
  grep -q "responding" /tmp/ui.xml && tapText "Wait" && sleep 2; true; }
for mode in light dark; do
  [ $mode = dark ] && adb shell cmd uimode night yes || adb shell cmd uimode night no
  adb shell pm clear $PKG >/dev/null; adb shell am start -n $PKG/com.qorvane.qorvpn.MainActivity >/dev/null; sleep 10
  clear_anr; shot "$mode 1 terms"
  tapText "I have read"; sleep 1; shot "$mode 2 terms ticked"
  tapText "Agree and continue"; sleep 3; clear_anr; tapText "Not now"; sleep 8
  tapText "Consent"; sleep 6   # Google's EU/UK ad consent form (debug builds act as if in the EU)
  clear_anr; shot "$mode 3 home"
  tapText "Connect"; sleep 2; shot "$mode 3b vpn info"
  tapText "Continue" || adb shell input tap 760 1611; sleep 3; tapText "OK" || shot "$mode debug after continue"; sleep 0.6; shot "$mode 4 connecting"
  sleep 8; clear_anr; shot "$mode 5 connected"
done
