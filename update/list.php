<?php
$l = json_decode(file_get_contents($argv[1]), true);
foreach (array_merge($l['packages'], $l['packages-dev']) as $p) { echo $p['name'], ' ', $p['version'], "\n"; }
