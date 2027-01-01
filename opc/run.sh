#!/usr/bin/env bash
# run.sh <project directory> <platform admin path>: OPcache of PHP-FPM in production, with three sets of values
set -u
here=$(cd "$(dirname "$0")" && pwd); cd "$1"; admin=$2; v=$(php -r 'echo PHP_MAJOR_VERSION,".",PHP_MINOR_VERSION;')
sudo apt-get update -qq; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx-light "php$v-fpm" > /dev/null 2>&1; "php-fpm$v" -v | head -1; php -v | head -1
sudo systemctl stop nginx "php$v-fpm" 2>/dev/null
cp "$here/state.php" public/opcache-state.php
root=$PWD/public; w=$RUNNER_TEMP/opc; mkdir -p "$w"
cat > "$w/fpm.conf" <<C
[global]
error_log = $w/fpm.log
daemonize = no
[www]
listen = 127.0.0.1:9000
pm = static
pm.max_children = 4
catch_workers_output = yes
C
cat > "$w/nginx.conf" <<C
worker_processes 1; pid $w/nginx.pid; error_log $w/nginx.log; daemon on;
events { worker_connections 256; }
http { access_log off; client_body_temp_path $w/b; proxy_temp_path $w/p; fastcgi_temp_path $w/f; uwsgi_temp_path $w/u; scgi_temp_path $w/s;
 fastcgi_read_timeout 300; fastcgi_buffers 64 32k; fastcgi_buffer_size 64k;
 server { listen 127.0.0.1:8080; root $root;
  location = /opcache-state.php { fastcgi_pass 127.0.0.1:9000; include /etc/nginx/fastcgi_params; fastcgi_param SCRIPT_FILENAME $root/opcache-state.php; }
  location / { try_files \$uri /index.php\$is_args\$args; }
  location ~ ^/index\.php(/|\$) { fastcgi_pass 127.0.0.1:9000; include /etc/nginx/fastcgi_params; fastcgi_split_path_info ^(.+\.php)(/.*)\$; fastcgi_param SCRIPT_FILENAME $root/index.php; fastcgi_param PATH_INFO \$fastcgi_path_info; }
 } }
C
nginx -c "$w/nginx.conf" || sudo cat "$w/nginx.log"
one() { # <name> <memory> <strings> <files> <passes>
  echo; echo "##### $1: memory $2, strings $3, files $4"
  PHP_INI_SCAN_DIR=/etc/php/$v/cli/conf.d "php-fpm$v" -c "/etc/php/$v/cli/php.ini" -y "$w/fpm.conf" -d opcache.jit=disable -d opcache.memory_consumption="$2" -d opcache.interned_strings_buffer="$3" -d opcache.max_accelerated_files="$4" > "$w/out-$1.log" 2>&1 & p=$!
  for i in $(seq 30); do curl -s -o /dev/null -f http://127.0.0.1:8080/opcache-state.php && break; sleep 1; done
  for n in $(seq "$5"); do echo "-- pass $n"; python3 -I "$here/warm.py" "$admin" 80 "$w/pages.json"; done
  kill "$p"; wait "$p" 2>/dev/null; sleep 1; grep -viE 'notice' "$w/fpm.log" | tail -n 3
}
one first 512 64 100000 1
echo "##### errors"; grep -hE 'CRITICAL|"level":500|level_name":"(CRITICAL|ERROR)|Uncaught' "$w/fpm.log" "$w"/out-*.log var/log/prod.log 2>/dev/null | sed 's/.*said into stderr: //' | cut -c1-900 | sort -u | head -15
tail -n 5 "$w/nginx.log"; grep -hE 'CRITICAL' var/log/prod.log 2>/dev/null | cut -c1-300 | sort | uniq -c | sort -rn | head -5; true
