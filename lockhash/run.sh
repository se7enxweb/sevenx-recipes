#!/usr/bin/env bash
# run.sh: does composer.lock fit composer.json, by Composer's own check, for every branch and the newest version of each line
set -u; php -v | head -1; composer --version | head -1; export COMPOSER_NO_INTERACTION=1; composer config -g github-oauth.github.com "$GH_TOKEN"
one(){ d=$(mktemp -d); ok=1; for f in composer.json composer.lock; do curl -sSf -o "$d/$f" "https://raw.githubusercontent.com/se7enxweb/$1/$3/$f" 2>/dev/null || { rm -f "$d/$f"; [ $f = composer.json ] && ok=0; }; done
  [ $ok = 1 ] || { echo "ROW|$1|$2|$3|no composer.json"; return; }
  (cd "$d"; composer validate --no-check-all --no-check-publish > v 2>&1; v=$?; why=$(grep -iE 'lock file|is invalid|error|required|: ' v | grep -v 'is valid' | head -2 | tr '\n' ' ' | cut -c1-200)
   if [ -f composer.lock ]; then composer install --dry-run --no-plugins --no-scripts --ignore-platform-reqs > i 2>&1; i=$?; w=$(grep -ciE 'lock file is not up to date' i); l=$([ "$(grep -c 'not up to date' v)" = 0 ] && echo right || echo wrong); r=$(grep -E 'is not present in the lock|does not satisfy|Required package' i v | head -1 | cut -c1-140)
   else i=-; w=-; l='no lock'; r=; fi; echo "ROW|$1|$2|$3|lock $l|validate $v|install $i|warning $w|${why}|$r"); }
for r in exponential-platform-nexus exponential-platform-legacy exponential-platform-dxp-skeleton exponential-platform-v4x-dxp-skeleton exponential-platform-nexus-starter exponential-platform-legacy-starter exponential-platform-dxp-starter exponential-starter exponential-static-site-starter; do
  for b in $(git ls-remote --heads https://github.com/se7enxweb/$r.git | sed 's#.*refs/heads/##' | grep -E '^(master|main|[0-9]+(\.[0-9]+)*\.x|4\.6)$'); do one $r branch $b; done
  for t in $(git ls-remote --tags --refs https://github.com/se7enxweb/$r.git | sed 's#.*refs/tags/##' | grep -E '^v?[0-9.]+$' | sort -V | awk '{k=$0; sub(/^v/,"",k); split(k,a,"."); l[a[1]"."a[2]]=$0; if(!((a[1]"."a[2]) in s)){s[a[1]"."a[2]]=1; o[++n]=a[1]"."a[2]}} END{for(i=1;i<=n;i++)print l[o[i]]}'); do one $r version $t; done
done
