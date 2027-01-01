<?php // pages.php <base> <file with the sign-in> <admin path of the Platform> <group>: the state group pages of both administrations
[, $b, $f, $g] = $argv; $w = json_decode(file_get_contents($f), true);
$browser = static function () { $c = curl_init(); curl_setopt_array($c, [CURLOPT_COOKIEFILE => '', CURLOPT_RETURNTRANSFER => true, CURLOPT_FOLLOWLOCATION => true, CURLOPT_TIMEOUT => 120]); return static function ($u, $p = null) use ($c) { curl_setopt_array($c, $p === null ? [CURLOPT_HTTPGET => true, CURLOPT_URL => $u] : [CURLOPT_POSTFIELDS => http_build_query($p), CURLOPT_URL => $u]); $h = (string)curl_exec($c); return [curl_getinfo($c, CURLINFO_RESPONSE_CODE), $h, (string)parse_url(curl_getinfo($c, CURLINFO_EFFECTIVE_URL), PHP_URL_PATH)]; }; };
$y = static fn ($x) => $x ? 'yes' : 'no';
$v = $browser(); $v("$b/legacy_admin/user/login"); $v("$b/legacy_admin/user/login", ['Login' => $w['l'], 'Password' => $w['p'], 'LoginButton' => 'Log in', 'RedirectURI' => '']);
[$c, $h, $u] = $v("$b/legacy_admin/state/groups");
echo "  page of Exponential 6, state groups: HTTP $c, group in the list: ", $y(str_contains($h, "state-group-$g\"") || str_contains($h, ">$g<")), ', edit button: ', $y(str_contains($h, "/state/group_edit/$g")), ', can be selected for removal: ', $y(str_contains($h, "data-identifier=\"$g\"")), "\n";
[$c, $h, $u] = $v("$b/legacy_admin/state/group_edit/$g"); echo "  page of Exponential 6, edit the group: HTTP $c at $u, form: ", $y(str_contains($h, 'ContentObjectStateGroup_identifier')), "\n";

// the attempt to remove the group, as the page would send it after its question
[$c, $h] = $v("$b/legacy_admin/state/groups"); $t = preg_match('/name="ezxform_token"[^>]*value="([^"]+)"|name=.ezxform_token.[^>]*content="([^"]+)"/', $h, $m) ? end($m) : (preg_match('/id="ezxform_token_js"[^>]*title="([^"]+)"/', $h, $m) ? $m[1] : '');
preg_match('/name="RemoveIDList\[\]" value="(\d+)" data-identifier="' . $g . '"/', $h, $m);
if (!$m) { echo "  page of Exponential 6, remove the group: not offered\n"; }
[$c, $h] = $v("$b/legacy_admin/state/groups", ['RemoveIDList' => [$m[1] ?? 2], 'RemoveButton' => '1', 'ConfirmRemove' => '1', 'ezxform_token' => $t]);
echo "  page of Exponential 6, remove the group, sent and confirmed: HTTP $c, still in the list: ", $y(str_contains($h, "state-group-$g\"")), ', token found: ', $y($t !== ''), "\n";
