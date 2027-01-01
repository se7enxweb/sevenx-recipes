<?php // role.php <base> <file with the sign-in> <role id>: opens the role and its policy in the Exponential 6 administration and saves both unchanged
[, $b, $f, $id] = $argv; $L = $argv[4] ?? 'StateGroup_ibexa_lock'; $w = json_decode(file_get_contents($f), true); $c = curl_init(); curl_setopt_array($c, [CURLOPT_COOKIEFILE => '', CURLOPT_RETURNTRANSFER => true, CURLOPT_FOLLOWLOCATION => true, CURLOPT_TIMEOUT => 120]);
$get = static function ($u, $q = null) use ($c) { curl_setopt_array($c, $q === null ? [CURLOPT_HTTPGET => true, CURLOPT_URL => $u] : [CURLOPT_POSTFIELDS => $q, CURLOPT_URL => $u]); $h = (string)curl_exec($c); return [curl_getinfo($c, CURLINFO_RESPONSE_CODE), $h, curl_getinfo($c, CURLINFO_EFFECTIVE_URL)]; };
// sends the form that has the button, with every field as the page shows it
$send = static function ($page, $button) use ($get, $b) {
    $d = new DOMDocument(); @$d->loadHTML('<?xml encoding="utf-8"?>' . $page[1]); $x = new DOMXPath($d); $k = $x->query("//form//*[@name='$button']")->item(0); if (!$k) { echo "  no button $button on ", $page[2], "\n"; exit(1); }
    $form = $x->query('ancestor::form', $k)->item(0); $q = [];
    foreach ($x->query('.//input|.//select|.//textarea', $form) as $e) { $n = $e->getAttribute('name'); $t = $e->getAttribute('type'); if ($n === '' || $e->hasAttribute('disabled') || in_array($t, ['submit', 'button', 'image', 'file'], true) || (in_array($t, ['checkbox', 'radio'], true) && !$e->hasAttribute('checked'))) { continue; }
        if ($e->nodeName === 'select') { foreach ($x->query('.//option[@selected]', $e) as $o) { $q[] = rawurlencode($n) . '=' . rawurlencode($o->getAttribute('value')); } } else { $q[] = rawurlencode($n) . '=' . rawurlencode($e->nodeName === 'textarea' ? $e->textContent : $e->getAttribute('value')); } }
    $q[] = rawurlencode($button) . '=1'; $u = $form->getAttribute('action'); return $get(str_starts_with($u, 'http') ? $u : $b . $u, implode('&', $q)); };
$get("$b/legacy_admin/user/login"); $get("$b/legacy_admin/user/login", http_build_query(['Login' => $w['l'], 'Password' => $w['p'], 'LoginButton' => 'Log in', 'RedirectURI' => '']));
$view = $get("$b/legacy_admin/role/view/$id"); echo "  page of the role: HTTP $view[0], names the limit: ", str_contains($view[1], $L) ? 'yes' : 'no', "\n";
$edit = $get("$b/legacy_admin/role/edit/$id"); echo "  edit the role: HTTP $edit[0]\n"; if (!preg_match('#/role/policyedit/(\d+)#', $edit[1], $m)) { echo "  no policy to edit\n"; exit(1); }
$pol = $get("$b/legacy_admin/role/policyedit/$m[1]"); preg_match('#<select[^>]*name="' . $L . '\[\]".*?</select>#s', $pol[1], $s); echo "  edit the policy: HTTP $pol[0], limit in the form: ", $s ? 'yes' : 'no', ', chosen: ', $s ? preg_match_all('#<option[^>]*selected#', $s[0]) : 0, ', all: ', $s ? trim(preg_replace('#\s+#', ' ', strip_tags($s[0]))) : '', "\n";
$back = $send($pol, 'UpdatePolicy'); echo "  policy saved: HTTP $back[0] at ", parse_url($back[2], PHP_URL_PATH), "\n"; $end = $send($back, 'Apply'); echo "  role saved: HTTP $end[0] at ", parse_url($end[2], PHP_URL_PATH), "\n";
// a new policy must not offer the group
$new = $get("$b/legacy_admin/role/edit/$id"); $new = $send($new, 'Discard'); echo "  cancelled at ", parse_url($new[2], PHP_URL_PATH), "\n";
