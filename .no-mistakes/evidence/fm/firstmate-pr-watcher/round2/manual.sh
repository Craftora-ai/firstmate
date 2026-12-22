# usage: manual.sh <label> <code-root> <planned|killed|history>
set -u
label=$1 root=$2 mode=$3
unset NO_MISTAKES_GATE FM_ROOT_OVERRIDE FM_STATE_OVERRIDE FM_DATA_OVERRIDE FM_CONFIG_OVERRIDE FM_PROJECTS_OVERRIDE
LAB=$(mktemp -d "${TMPDIR:-/tmp}/fm-lab.XXXXXX"); LAB=$(cd "$LAB" && pwd -P); "$root/bin/fm-lab-home.sh" create "$LAB" >/dev/null
export FM_HOME=$LAB FM_POLL=1 FM_SIGNAL_GRACE=0 FM_CHECK_INTERVAL=999999 FM_HEARTBEAT=999999 FM_ARM_CONFIRM_TIMEOUT=40
s=$LAB/state
echo "=== $label / $mode === lab=$LAB"
until_text(){ i=0; while [ $i -lt 600 ] && ! grep -q "$2" "$1" 2>/dev/null; do sleep .1; i=$((i+1)); done; }
ack(){ "$root/bin/fm-wake-drain.sh" > $LAB/drain.out 2>&1; cat $LAB/drain.out | cut -c1-200; a=$(grep -ho -- '--ack-through [0-9]* --recovery-generation [A-Za-z0-9._-]*' $LAB/drain.out | tail -1); echo "\$ fm-wake-drain.sh $a"; [ -z "$a" ] || "$root/bin/fm-wake-drain.sh" $a; }
report(){ cat "$1"; echo "marker: $(cat $s/.watcher-down 2>/dev/null)"; if kill -0 $2 2>/dev/null; then echo "arm: still parked"; else echo "arm: EXITED (woke the operator)"; fi; }
echo '$ fm-watch-arm.sh'; "$root/bin/fm-watch-arm.sh" > $LAB/a1 2>&1 & p1=$!
until_text $LAB/a1 'started pid='; cat $LAB/a1
echo "$ echo 'done: scout one finished' >> scout.status"
printf 'done [at=%s]: scout one finished\n' "$(date +%s)" >> $s/scout.status
until_text $LAB/a1 '^signal:'; cat $LAB/a1; wait $p1
if [ $mode = history ]; then
  # an already-presented completion must not wake the operator again on the next arm
  echo '$ drain+ack'; ack
  # further line lands and is presented by a second drain while no watcher runs
  printf 'needs-decision [at=%s]: pick A or B\n' "$(date +%s)" >> $s/scout.status
  echo '$ (append "needs-decision: pick A or B" with no watcher running) ; drain+ack'; ack
fi
echo '$ fm-watch-arm.sh'; "$root/bin/fm-watch-arm.sh" > $LAB/a2 2>&1 & p2=$!
if [ $mode = history ]; then sleep 12; echo "-- 12s later"; report $LAB/a2 $p2; 
else
  until_text $LAB/a2 'started pid='; sleep 4; cat $LAB/a2
  if ! kill -0 $p2 2>/dev/null; then echo '(recovery wake; drain, ack, arm again)'; ack; "$root/bin/fm-watch-arm.sh" > $LAB/a2 2>&1 & p2=$!; until_text $LAB/a2 'started pid='; sleep 4; cat $LAB/a2; fi
  echo '$ drain+ack'; ack; echo "marker after ack: $(cat $s/.watcher-down)"
  w=$(cat $s/.watch.lock/pid)
  if [ $mode = planned ]; then echo '$ fm-watch-arm.sh --restart'; "$root/bin/fm-watch-arm.sh" --restart > $LAB/a3 2>&1 & p2=$!
  else echo "\$ kill -KILL $w; fm-watch-arm.sh"; kill -KILL $w; sleep 1; "$root/bin/fm-watch-arm.sh" > $LAB/a3 2>&1 & p2=$!; fi
  until_text $LAB/a3 'started pid='; sleep 8; echo "-- 8s later"; report $LAB/a3 $p2
fi
if kill -0 $p2 2>/dev/null; then
  o=$LAB/a3; [ $mode = history ] && o=$LAB/a2
  echo "$ echo 'done: new scout completion' >> scout2.status"; printf 'done [at=%s]: new scout completion\n' "$(date +%s)" >> $s/scout2.status
  i=0; while [ $i -lt 300 ] && kill -0 $p2 2>/dev/null; do sleep .1; i=$((i+1)); done; report $o $p2
fi
"$root/bin/fm-watch-arm.sh" --stop >/dev/null 2>&1
echo "=== end"
