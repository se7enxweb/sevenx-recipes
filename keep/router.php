<?php // for PHP's own server: files of public/ are sent as they are, everything else goes to index.php
if (is_file($_SERVER['DOCUMENT_ROOT'] . rawurldecode((string)parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH)))) { return false; }
$_SERVER['SCRIPT_FILENAME'] = $_SERVER['DOCUMENT_ROOT'] . '/index.php'; $_SERVER['SCRIPT_NAME'] = $_SERVER['PHP_SELF'] = '/index.php';
return require $_SERVER['SCRIPT_FILENAME'];
