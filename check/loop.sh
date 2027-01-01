#!/usr/bin/env bash
# loop.sh <rounds> <options of php> : every round starts the server anew, without the caches of Exponential
sizes=$1; shift; rounds=$(wc -w <<< "$sizes")
ulimit -c unlimited
out="$GITHUB_WORKSPACE/result"; mkdir -p "$out" /tmp/cores
ended=0; end=$((SECONDS + 2100))
for i in $(seq 1 "$rounds"); do mem=$(cut -d" " -f"$i" <<< "$sizes")
  [ $SECONDS -lt $end ] || { echo "time is over after $((i - 1)) rounds"; break; }
  # every round has the files of the first one
  if [ "$i" = 1 ]; then echo '<?php $s = opcache_get_status(false); echo json_encode(["full" => $s["cache_full"], "used" => round($s["memory_usage"]["used_memory"]/1048576,1), "free" => round($s["memory_usage"]["free_memory"]/1048576,1), "scripts" => $s["opcache_statistics"]["num_cached_scripts"], "jit" => $s["jit"]["on"], "jit_free" => $s["jit"]["buffer_free"]]);' > public/opcache-state.php; sudo tar cf /tmp/before.tar . ; lscpu | grep 'Model name'; free -m | sed -n 2p
  else find . -mindepth 1 -maxdepth 1 -exec rm -rf {} +; tar xf /tmp/before.tar; fi
  ( php -d opcache.memory_consumption=$mem "$@" -S 127.0.0.1:8080 -t public > "$out/server-$i.log" 2>&1 & p=$!; echo $p > "$out/pid"; wait $p; echo "$?" > "$out/status-$i" ) &
  for n in $(seq 1 60); do curl -s -o /dev/null http://127.0.0.1:8080/ && break; sleep 1; done
  p=$(cat "$out/pid")
  for path in / /admin/login; do curl -s -L -o /dev/null "http://127.0.0.1:8080$path"; done
  php tests/DualKernel/storage.php upload http://127.0.0.1:8080 > "$out/storage-$i.txt" 2>&1 || echo "round $i: storage.php failed"
  before=$(curl -s http://127.0.0.1:8080/opcache-state.php)
  for path in /legacy_site/ /legacy_admin/user/login; do printf '%s ' "$path $(curl -s -o /dev/null -w '%{http_code} %{time_total}' "http://127.0.0.1:8080$path")"; done
  s=$SECONDS; php tests/DualKernel/sign_in.php http://127.0.0.1:8080 > "$out/sign-in-$i.txt" 2>&1; r=$?
  after=$(curl -s -m 20 http://127.0.0.1:8080/opcache-state.php); echo; echo "ROUND $i memory=$mem before Exponential: $before; after the sign-in: $after"
  peak=$(grep VmHWM "/proc/$p/status" 2>/dev/null | xargs)
  sleep 1
  if [ -f "$out/status-$i" ]; then
    ended=$((ended + 1)); echo; echo "ROUND $i: THE SERVER ENDED, status $(cat "$out/status-$i"), sign_in $r"
    grep FAIL "$out/sign-in-$i.txt"; tail -n 5 "$out/server-$i.log" | cut -c1-500
    sudo dmesg | tail -n 5
    for c in /tmp/cores/core.*; do
      [ -f "$c" ] || continue
      ls -la "$c"; ver=$(php -r 'echo PHP_VERSION;')
      [ -f /tmp/php.gdb ] || curl -sSfL -o /tmp/php.gdb "https://raw.githubusercontent.com/php/php-src/php-$ver/.gdbinit" || true
      sudo chmod a+r "$c"
      timeout 300 gdb -batch -ex 'set pagination off' -ex 'info signal' -ex 'bt 60' -ex 'info registers' -ex 'x/8i $pc' -ex 'source /tmp/php.gdb' -ex 'zbacktrace' "$(readlink -f "$(command -v php)")" "$c" > "$out/gdb-$i.txt" 2>&1
      cut -c1-400 "$out/gdb-$i.txt" | grep -v '^\[New LWP\|^warning: .*debug' | head -150
      sudo mv "$c" "/tmp/cores/seen-$i"
    done
  else
    echo "ROUND $i: alive, sign_in $r in $((SECONDS - s)) s, $peak"; [ $r = 0 ] || cat "$out/sign-in-$i.txt"
    kill "$p"
  fi
  while kill -0 "$p" 2>/dev/null; do sleep 0.2; done; sleep 0.5
done
echo "RESULT: the server ended by itself in $ended rounds"
