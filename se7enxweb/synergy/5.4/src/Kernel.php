<?php

namespace App;

use Symfony\Bundle\FrameworkBundle\Kernel\MicroKernelTrait;
use Symfony\Component\HttpKernel\Kernel as BaseKernel;

class Kernel extends BaseKernel
{
    use MicroKernelTrait;

    public function __construct(string $environment, bool $debug)
    {
        parent::__construct($environment, $debug);

        // Messages of PHP go to its log, not into the page: PHP 8.4 with OPcache prints those about deprecated code
        // without calling the error handler, and no session could start. The debug toolbar shows all others.
        ini_set('display_errors', '0');
    }
}
