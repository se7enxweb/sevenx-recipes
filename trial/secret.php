<?php // which secret counts; never prints a value
error_reporting(0); ini_set('display_errors','0'); require 'vendor/autoload.php';
(new Symfony\Component\Dotenv\Dotenv())->bootEnv('.env'); $k=new App\Kernel($_SERVER['APP_ENV'],false); $k->boot(); try { $x=(string)$k->getContainer()->getParameter('kernel.secret'); } catch (\Throwable $t) { echo 'NONE (',(new ReflectionClass($t))->getShortName(),")\n"; exit; }
echo $x===''?'EMPTY':($x===getenv('TPL')?'TEMPLATE':(preg_match('/^[0-9a-f]{32,}$/',$x)?'generated':'another')),"\n";
