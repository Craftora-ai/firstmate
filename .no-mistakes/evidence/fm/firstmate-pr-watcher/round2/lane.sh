d=$1; shift
for t in "$@"; do s=$(date +%s); bash tests/$t.test.sh > $d/$t.log 2>&1; echo "exit=$? secs=$(( $(date +%s)-s ))" >> $d/$t.log; done
