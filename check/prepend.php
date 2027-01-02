<?php // notes who raises the first messages of a request, and changes nothing
set_error_handler(function ($t, $m, $f, $l) {
    static $n = 0;
    if ($n++ < 2) { ob_start(); debug_print_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 45); file_put_contents(getenv('NOTE'), "## $t $m\n" . ob_get_clean() . "\n", FILE_APPEND); }
    return false;
});
