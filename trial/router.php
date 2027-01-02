<?php // for PHP's own server: files are sent as they are, everything else goes to the front controller
$e = getenv('ENTRY'); if (is_file($_SERVER['DOCUMENT_ROOT'] . rawurldecode((string)parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH)))) { return false; }
$_SERVER['SCRIPT_FILENAME'] = $_SERVER['DOCUMENT_ROOT'] . '/' . $e; $_SERVER['SCRIPT_NAME'] = $_SERVER['PHP_SELF'] = '/' . $e;
return require $_SERVER['SCRIPT_FILENAME'];
