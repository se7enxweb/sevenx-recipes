<?php
$s = opcache_get_status(false); $c = opcache_get_configuration()['directives']; $m = $s['memory_usage']; $i = $s['interned_strings_usage']; $n = $s['opcache_statistics'];
$mb = static fn ($b) => round($b / 1048576, 1);
echo json_encode(['version' => PHP_VERSION, 'sapi' => PHP_SAPI, 'set' => [$c['opcache.memory_consumption'] / 1048576, $c['opcache.interned_strings_buffer'], $c['opcache.max_accelerated_files']], 'jit' => $s['jit']['on'] ?? false,
    'full' => $s['cache_full'], 'used' => $mb($m['used_memory']), 'wasted' => $mb($m['wasted_memory']), 'free' => $mb($m['free_memory']),
    'strings_used' => $mb($i['used_memory']), 'strings_size' => $mb($i['buffer_size']), 'strings_free' => $mb($i['free_memory']), 'scripts' => $n['num_cached_scripts'], 'keys' => $n['num_cached_keys'], 'max_keys' => $n['max_cached_keys'],
    'oom_restarts' => $n['oom_restarts'], 'hash_restarts' => $n['hash_restarts'], 'hit_rate' => round($n['opcache_hit_rate'], 1)]), "\n";
