#!/bin/bash
# barbarian vp tr (Amiga version, Turkish) - RG353V test launcher v1
# QB64-PE native ARM64 build, Xorg VT2 (same pattern as aquanox v12)
# ES'nin cocugu olarak calisir; ES durunca olmemesi icin transient SERVICE sart.

source /opt/system/Tools/PortMaster/control.txt

GAMEDIR="/$directory/ports/barbarian-vp-tr"
LOG="$GAMEDIR/log.txt"
MYUSER="$(id -un)"

log() { echo "$(date '+%H:%M:%S') $*" >> "$LOG"; }

if [ "$1" != "--detached" ]; then
  [ -f "$LOG" ] && mv "$LOG" "$GAMEDIR/log.prev.txt"
  log "=== barbarian vp tr v1 basladi ==="
  UNIT="barbarianvptr-run-$(date +%s)"
  log "transient service ile ayriliyor ($UNIT)"
  sudo -n systemd-run --unit="$UNIT" --uid="$MYUSER" -- bash "$0" --detached >> "$LOG" 2>&1
  log "systemd-run cikis: $?"
  exit 0
fi

sleep 1
log "service kopya basladi, pid $$"
export DISPLAY=:0

log "ES durduruluyor"
sudo -n systemctl stop emulationstation.service
log "ES stop cikis: $? (ES: $(systemctl is-active emulationstation.service))"
sleep 1

log "Xorg baslatiliyor"
sudo -n openvt -c 2 -f -s -- Xorg :0 vt2 -ac >> "$LOG" 2>&1
log "openvt cikis: $?"
sleep 2
for i in $(seq 1 20); do DISPLAY=:0 xdpyinfo >/dev/null 2>&1 && break; sleep 0.5; done
if DISPLAY=:0 xdpyinfo >/dev/null 2>&1; then log "X hazir"; else log "X HAZIR DEGIL!"; fi

export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
# v3: $GPTOKEYB kullan (control.txt'den, -sudokill dahil) — dogrudan gptokeyb
# cagirmak -sudokill'i atliyordu, o yuzden Select+Start hic calismiyordu.
# -sudokill sonraki kelimeyi (uygulama adi) tuketir.
$GPTOKEYB "barbarianAMIGA-arm64" -c "$GAMEDIR/barbarian-vp.gptk" >> "$LOG" 2>&1 &
log "gptokeyb baslatildi, pid $!"

log "Oyun baslatiliyor"
# v2: mesa donanim surucusu (rockchip) yuklenemiyor, Zink'e dusup cokus (139) yapiyor.
# Yazilim cizim (llvmpipe/swrast) zorunlu: cihazda swrast_dri.so var.
export LIBGL_ALWAYS_SOFTWARE=1
cd "$GAMEDIR" || exit 1
# v2 (Select+Start): oyun onde degil arkada calisir; Select+Start gptokeyb'yi
# oldurur (sudokill) -> dongu biter -> oyun da kapatilir. Oyun kendi kendine
# biterse (menu 7) de ayni sekilde cikilir.
./barbarianAMIGA-arm64 >> "$LOG" 2>&1 &
GAMEPID=$!
log "Oyun baslatiliyor, pid $GAMEPID"
sleep 2
if ! pgrep -x gptokeyb >/dev/null; then
  log "UYARI: gptokeyb calismiyor, oyun bitene kadar beklenilecek"
  wait "$GAMEPID" 2>/dev/null
else
  while kill -0 "$GAMEPID" 2>/dev/null && pgrep -x gptokeyb >/dev/null; do sleep 1; done
  if kill -0 "$GAMEPID" 2>/dev/null; then
    log "gptokeyb bitti (Select+Start?), oyun kapatiliyor"
    kill "$GAMEPID" 2>/dev/null; sleep 1; kill -9 "$GAMEPID" 2>/dev/null
  fi
  wait "$GAMEPID" 2>/dev/null
fi
log "Oyun bitti, cikis: $?"

log "Temizlik"
pkill -x gptokeyb 2>/dev/null
pkill -x gptokeyb2 2>/dev/null
sudo -n pkill -x Xorg 2>/dev/null
sudo -n systemctl start emulationstation.service
sudo -n chvt 1
log "=== bitti, ES geri acildi ==="
