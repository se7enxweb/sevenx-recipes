<?php // for PHP's own server: files are sent as they are, everything else goes to the front controller
$e = getenv('ENTRY'); if (is_file($_SERVER['DOCUMENT_ROOT'] . rawurldecode((string)parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH)))) { return false; }
if (function_exists('pcntl_alarm')) { pcntl_async_signals(true); pcntl_signal(SIGALRM, static function () { $t = []; foreach (debug_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 40) as $c) { $t[] = ($c['class'] ?? '') . '::' . $c['function'] . ':' . ($c['line'] ?? ''); } file_put_contents(getenv('SLOW_LOG'), $_SERVER['REQUEST_METHOD'] . ' ' . parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH) . "\n  " . implode("\n  ", $t) . "\n", FILE_APPEND); pcntl_alarm(30); }); pcntl_alarm(30); register_shutdown_function(static function () { pcntl_alarm(0); }); }
$_SERVER['SCRIPT_FILENAME'] = $_SERVER['DOCUMENT_ROOT'] . '/' . $e; $_SERVER['SCRIPT_NAME'] = $_SERVER['PHP_SELF'] = '/' . $e;
return require $_SERVER['SCRIPT_FILENAME'];
