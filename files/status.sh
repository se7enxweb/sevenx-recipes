#!/usr/bin/env bash
# Runs the status file and the values exactly as the guide prints them, behind nginx and PHP-FPM
set -eu
w=$RUNNER_TEMP/s; mkdir -p "$w/public"; v=8.5
awk '/^---- DE/{exit} /^```php$/{on=1;next} /^```$/{on=0} on' files/section.txt > "$w/public/opcache-status.php"
awk '/^---- DE/{exit} /^```ini$/{on=1;next} /^```$/{on=0} on' files/section.txt > "$w/guide.ini"; cat "$w/public/opcache-status.php" "$w/guide.ini"
echo '<?php echo "ok";' > "$w/public/index.php"
sudo apt-get update -qq; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx-light php$v-fpm > /dev/null; sudo systemctl stop nginx php$v-fpm
sudo cp "$w/guide.ini" /etc/php/$v/fpm/conf.d/99-guide.ini
sudo tee /etc/nginx/sites-enabled/default > /dev/null <<C
server { listen 127.0.0.1:8080; root $w/public; index index.php;
 location ~ \.php\$ { fastcgi_pass unix:/run/php/php$v-fpm.sock; include fastcgi_params; fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name; } }
C
sudo chmod -R a+rX "$w" /home/runner; sudo systemctl start php$v-fpm nginx; sleep 2
curl -s http://127.0.0.1:8080/index.php; echo; curl -s -i http://127.0.0.1:8080/opcache-status.php | tee "$w/out"
for x in cache_full free_memory interned_strings_usage num_cached_keys max_cached_keys oom_restarts hash_restarts; do grep -q "\[$x\]" "$w/out" || { echo "MISSING $x"; exit 1; }; done; echo "PASS"
