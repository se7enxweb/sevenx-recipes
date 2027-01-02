<?php // notes the state of PHP at the first output of a request, and changes nothing
ob_start(function ($b) {
    static $n = 0;
    if ($n++ < 1 && '' !== $b) {
        $h = set_error_handler(null); set_error_handler($h);
        $o = is_array($h) && is_object($h[0]) ? $h[0] : null; $s = 'handler ' . ($o ? get_class($o) : gettype($h));
        if ($o) { foreach (['loggedErrors', 'thrownErrors', 'screamedErrors', 'scopedErrors'] as $p) { try { $r = new ReflectionProperty($o, $p); $r->setAccessible(true); $s .= " $p=" . $r->getValue($o); } catch (Throwable $e) { } } }
        $s .= ' error_reporting=' . error_reporting() . ' display_errors=' . ini_get('display_errors') . ' PHP ' . PHP_VERSION . ' ' . PHP_SAPI . "\n" . substr(strip_tags($b), 0, 250) . "\n";
        foreach (debug_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 45) as $i => $f) { $s .= "#$i " . ($f['class'] ?? '') . ($f['type'] ?? '') . ($f['function'] ?? '') . ' ' . ($f['file'] ?? '-') . ':' . ($f['line'] ?? '') . "\n"; }
        file_put_contents($_SERVER['NOTE'] ?? getenv('NOTE'), $s, FILE_APPEND);
    }
    return $b;
}, 1);
