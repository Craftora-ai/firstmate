# usage: history2.sh <label> <code-root>. Lines land after the watcher closed and are presented by the drain of its wake.
set -u
label=$1 root=$2
unset NO_MISTAKES_GATE FM_ROOT_OVERRIDE FM_STATE_OVERRIDE FM_DATA_OVERRIDE FM_CONFIG_OVERRIDE FM_PROJECTS_OVERRIDE
LAB=$(mktemp -d "${TMPDIR:-/tmp}/fm-lab.XXXXXX"); LAB=$(cd "$LAB" && pwd -P); "$root/bin/fm-lab-home.sh" create "$LAB" >/dev/null
export FM_HOME=$LAB FM_POLL=1 FM_SIGNAL_GRACE=0 FM_CHECK_INTERVAL=999999 FM_HEARTBEAT=999999 FM_ARM_CONFIRM_TIMEOUT=40
s=$LAB/state; echo "=== $label / presented history === lab=$LAB"
wait_exit(){ i=0; while [ $i -lt $2 ] && kill -0 $1 2>/dev/null; do sleep .1; i=$((i+1)); done; }
say(){ printf '%s [at=%s]: %s\n' "$1" "$(date +%s)" "$2" >> $s/scout.status; echo "[append to scout.status] $1: $2"; }
state(){ kill -0 $1 2>/dev/null && echo "arm: still parked" || echo "arm: EXITED (woke the operator)"; }
"$root/bin/fm-watch-arm.sh" > $LAB/a1 2>&1 & p=$!
i=0; while [ $i -lt 400 ] && ! grep -q 'started pid=' $LAB/a1; do sleep .1; i=$((i+1)); done
say done 'scout one finished'; wait_exit $p 300; cat $LAB/a1
say done 'scout one follow-up finished'
echo '$ fm-wake-drain.sh'; "$root/bin/fm-wake-drain.sh" > $LAB/d 2>&1; cat $LAB/d
a=$(grep -o -- '--ack-through [0-9]* --recovery-generation [A-Za-z0-9._-]*' $LAB/d | tail -1); echo "\$ fm-wake-drain.sh $a"; "$root/bin/fm-wake-drain.sh" $a
echo '$ fm-watch-arm.sh'; "$root/bin/fm-watch-arm.sh" > $LAB/a2 2>&1 & p=$!
sleep 12; echo '-- 12s later'; cat $LAB/a2; state $p
if kill -0 $p 2>/dev/null; then say needs-decision 'pick A or B'; wait_exit $p 300; cat $LAB/a2; state $p; "$root/bin/fm-wake-drain.sh" 2>&1; fi
"$root/bin/fm-watch-arm.sh" --stop
