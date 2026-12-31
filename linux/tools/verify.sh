#!/bin/bash
# Compares BLOOD TRAIL's numbers with Linux's own tools and prints every mismatch.  Usage: bash linux/tools/verify.sh [path to bt]
cd "$(dirname "$0")/../.."; T=$(mktemp -d -p "$HOME"); trap 'rm -rf "${T:?}"' EXIT; B=${1:-out/linux/dist/bt}; [ -x "$B" ] || { echo "Build first: bash linux/build.sh release"; exit 1; }
"$B" --tsv > "$T/bt" || exit 1
for d in /proc/[0-9]*; do a=$(awk '/^Anonymous:/{print $2}' "$d/smaps_rollup" 2>/dev/null); [ -n "$a" ] && echo "${d#/proc/} $a"; done > "$T/smaps"
ss -tnpH state established > "$T/ss"; free -b > "$T/free"; ps -e --no-headers | wc -l > "$T/ps"
echo "== memory per process (off by more than 5% and 3 MB)"
awk -F'\t' 'NR==FNR{split($0,a," ");m[a[1]]=a[2]/1024;next}
 $1=="proc"{x=$3/1048576;if(!($2 in m)){other++;next}n++;d=x-m[$2];if(d<0)d=-d;if(d>3&&d>m[$2]*0.05){bad++;printf "  pid %s: ours %.1f MB, smaps %.1f MB\n",$2,x,m[$2]}}
 END{printf "  compared %d, mismatches %d, not shown by smaps %d\n",n,bad,other}' "$T/smaps" "$T/bt"
echo "== system row: every process once, and the memory adds up"
awk -F'\t' '$1=="app"{a+=$3;n+=$5}$1=="rest"{n++;if($4=="unknown")h++;else r+=$4}$1=="procs"{p=$2}$1=="mem_used"{u=$2}$1=="loose"{l=$2}
 END{m=1048576;printf "  processes %d of %d, memory hidden for %d\n  apps %.0f + rest %.0f + loose %s = used %.0f MB\n",n,p,h,a/m,r/m,l=="unknown"?l:sprintf("%.0f",l/m),u/m
 if(p-n>1||n>p||(l=="unknown"?a+r<u:a+r+l-u>m||u-a-r-l>m)){print "  MISMATCH";exit 1}}' "$T/bt"; row=$?
echo "== connections (< ours only, > ss only; pid 0 is hidden by Linux)"
awk -F'\t' '$1=="conn"{print $2,$3,$4}' "$T/bt" | sort > "$T/a"
awk '{q=$4;p=q;sub(/.*:/,"",p);sub(/:[0-9]+$/,"",q);gsub(/[][]/,"",q);sub(/^::ffff:/,"",q);sub(/%.*/,"",q);i=0;if(match($0,/pid=[0-9]+/))i=substr($0,RSTART+4,RLENGTH-4);if(q!~/^127\./&&q!="::1")print i,q,p}' "$T/ss" | sort > "$T/b"
diff "$T/a" "$T/b" | grep '^[<>]'; echo "  ours $(wc -l < "$T/a"), ss $(wc -l < "$T/b"), owner known $(grep -vc '^0 ' "$T/a")"
echo "== processes"; awk -F'\t' '$1=="procs"{print "  ours " $2}' "$T/bt"; echo "  ps   $(cat "$T/ps")"
echo "== memory used"; awk -F'\t' '$1=="mem_used"{printf "  ours %.0f MB\n",$2/1048576}' "$T/bt"; awk '/^Mem/{printf "  free %.0f MB\n",($2-$7)/1048576}' "$T/free"
echo "== disk free"; awk -F'\t' '$1=="disk_free"{printf "  ours %d MB\n",$2/1048576}' "$T/bt"; df -B1M --output=avail / | tail -1 | awk '{print "  df   "$1" MB"}'
echo "== cpu"; awk -F'\t' '$1=="cpu_total"{t=$2}$1=="cpu_busy"{b=$2}END{printf "  ours %.1f%% busy\n",b*100/t}' "$T/bt"; vmstat 1 2 | tail -1 | awk '{print "  vmstat " 100-$15-$16 "% busy"}'
echo "== folders (KB on the disk)"
awk -F'\t' '$1=="junk"&&$7!=""{print $4"\t"$6"\t"$7}' "$T/bt" | while IFS=$'\t' read -r b d p; do k=$(find "$p" -type f -printf '%i %k\n' 2>/dev/null | sort -u | awk '{s+=$2}END{print s+0}'); [ "$b" = unknown ] && echo "  unknown (refused $d): $p" || echo "  ours $((b/1024)), find $k (refused $d): $p"; done
exit $row
