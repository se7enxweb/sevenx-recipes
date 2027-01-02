<?php
$root = $argv[1];
$find = static function (string $name) use ($root): bool {
    foreach ([$root . '/kernel', $root . '/kernel/private/modules', ...(glob($root . '/extension/*/modules', GLOB_ONLYDIR) ?: [])] as $d) {
        if (is_file($d . '/' . $name . '/module.php')) { return true; }
    }
    return false;
};
echo count(glob($root . '/extension/*/modules', GLOB_ONLYDIR)), " directories of extensions\n";
foreach (['content', 'there-is-no-such-page'] as $name) {
    $t = [];
    for ($i = 0; $i < 200; ++$i) { clearstatcache(true); $s = hrtime(true); $find($name); $t[] = (hrtime(true) - $s) / 1e6; }
    sort($t); printf("%s: median %.3f ms, slowest %.3f ms\n", $name, $t[100], $t[199]);
}
