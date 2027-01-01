<?php // names the settings the compiled container reads and does not find; never prints a value
error_reporting(0); ini_set('display_errors','0'); require 'vendor/autoload.php';
(new Symfony\Component\Dotenv\Dotenv())->bootEnv('.env');
$k=new App\Kernel($_SERVER['APP_ENV'],false); $k->boot(); $c=$k->getContainer(); $x=[]; $d=dirname((new ReflectionObject($c))->getFileName());
foreach(new RecursiveIteratorIterator(new RecursiveDirectoryIterator($d,FilesystemIterator::SKIP_DOTS)) as $f) if($f->getExtension()==='php'&&preg_match_all("/getEnv\\('((?:[^'\\\\]|\\\\.)+)'\\)/",file_get_contents($f->getPathname()),$m)) foreach($m[1] as $e) $x[stripslashes($e)]=1;
$g=new ReflectionMethod(Symfony\Component\DependencyInjection\Container::class,'getEnv'); $g->setAccessible(true); $r=[];
foreach(array_keys($x) as $e) try { $g->invoke($c,(string)$e); } catch(Symfony\Component\DependencyInjection\Exception\EnvNotFoundException $t) { $r[preg_match('/not found: "(\w+)"/',$t->getMessage(),$m)?$m[1]:$e]=1; } catch(\Throwable $t) { $r["$e:".get_class($t)]=1; }
ksort($r); fwrite(STDERR,count($x)." read\n"); echo implode("\n",array_keys($r)),$r?"\n":'';
