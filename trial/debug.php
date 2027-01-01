<?php // what Twig really uses in this environment, and how the sign-in page is compiled
require getcwd() . '/vendor/autoload.php'; (new Symfony\Component\Dotenv\Dotenv())->bootEnv(getcwd() . '/.env');
$k = new App\Kernel($_SERVER['APP_ENV'], $_SERVER['APP_ENV'] !== 'prod'); $k->boot(); $c = $k->getContainer();
try { $t = (new ReflectionMethod($c, 'get'))->invoke($c->has('test.service_container') ? $c->get('test.service_container') : $c, 'twig');
echo '  Twig: ', get_class($t), ', debug ', var_export($t->isDebug(), true), ', useYield ', var_export($t->useYield(), true), "\n";
} catch (Throwable $e) { echo '  Twig: not readable here'; }
