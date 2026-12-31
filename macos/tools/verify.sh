#!/bin/bash
# Compares BLOOD TRAIL's numbers with macOS's own tools and prints every mismatch.  Usage: bash macos/tools/verify.sh
cd "$(dirname "$0")/../.."; T=$(mktemp -d); trap 'rm -rf "${T:?}"' EXIT; B=out/macos/dist/bt; [ -x "$B" ] || { echo "Build first: bash macos/build.sh release"; exit 1; }
top -l 1 -stats pid,mem > "$T/top" & lsof -nP -a -u "$(id -un)" -iTCP -sTCP:ESTABLISHED > "$T/lsof" 2>/dev/null & "$B" --tsv > "$T/bt"; wait
echo "== memory per process (off by more than 5% and 3 MB)"
awk -F'\t' 'function mb(s){gsub(/[+-]/,"",s);u=substr(s,length(s));v=s+0;return u=="K"?v/1024:u=="G"?v*1024:u=="B"?v/1048576:v}
 NR==FNR{split($0,a," ");if(a[1]~/^[0-9]+[*+-]?$/){p=a[1]+0;m[p]=mb(a[2])}next}
 $1=="proc"{x=$3/1048576;if(!($2 in m)){gone++;next}n++;d=x-m[$2];if(d<0)d=-d;if(d>3&&d>m[$2]*0.05){bad++;printf "  pid %s: ours %.1f MB, top %.1f MB\n",$2,x,m[$2]}}
 END{printf "  compared %d, mismatches %d, only in ours %d\n",n,bad,gone}' "$T/top" "$T/bt"
echo "== system row: every process once, and the memory adds up"
awk -F'\t' '$1=="app"{a+=$3;n+=$5}$1=="rest"{n++;if($4=="unknown")h++;else r+=$4}$1=="procs"{p=$2}$1=="mem_used"{u=$2}$1=="loose"{l=$2}
 END{m=1048576;printf "  processes %d of %d, memory hidden for %d\n  apps %.0f + rest %.0f + loose %s = used %.0f MB\n",n,p,h,a/m,r/m,(l=="unknown"?l:sprintf("%.0f",l/m)),u/m
 if(p-n>1||n>p||(l=="unknown"&&a+r<u)||(l!="unknown"&&(a+r+l-u>m||u-a-r-l>m))){print "  MISMATCH";exit 1}}' "$T/bt"; row=$?
echo "== connections (< ours only, > lsof only)"
awk -F'\t' '$1=="conn"{print $2,$3,$4}' "$T/bt" | sort -u > "$T/a"
awk 'NR>1{n=split($9,q,"->");r=q[2];p=r;sub(/.*:/,"",p);sub(/:[0-9]+$/,"",r);gsub(/[][]/,"",r);if(r!~/^127\./&&r!="::1")print $2,r,p}' "$T/lsof" | sort -u > "$T/b"
diff "$T/a" "$T/b" | grep '^[<>]'; echo "  ours $(wc -l < "$T/a"), lsof $(wc -l < "$T/b")"
echo "== folders (KB on the disk)"
awk -F'\t' '$1=="junk"&&$7!=""{print $4"\t"$6"\t"$7}' "$T/bt" | while IFS=$'\t' read -r b d p; do k=$(du -skx "$p" 2>/dev/null | cut -f1); [ "$b" = unknown ] && echo "  unknown (refused $d): $p" || echo "  ours $((b/1024)), du $k: $p"; done
echo "== disk free"; awk -F'\t' '$1=="disk_free"{printf "  ours %d KB\n",$2/1024}' "$T/bt"; df -k / | awk 'NR==2{print "  df   "$4" KB"}'
echo "== cpu"; awk -F'\t' '$1=="cpu_total"{t=$2}$1=="cpu_busy"{b=$2}END{printf "  ours %.1f%% busy\n",b*100/t}' "$T/bt"; top -l 2 -n 0 | grep 'CPU usage' | tail -1
exit $row
