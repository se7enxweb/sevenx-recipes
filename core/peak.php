<?php // the highest use of memory of the command, for the log
register_shutdown_function(static function () { register_shutdown_function(static function () { file_put_contents(getenv('PEAK'), sprintf("%.0f MB  %s\n", memory_get_peak_usage(true) / 1048576, implode(' ', $_SERVER['argv'] ?? [])), FILE_APPEND); }); });
