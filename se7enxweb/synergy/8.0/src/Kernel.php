<?php

namespace App;

use Symfony\Bundle\FrameworkBundle\Kernel\MicroKernelTrait;
use Symfony\Component\HttpKernel\Kernel as BaseKernel;

class Kernel extends BaseKernel
{
    use MicroKernelTrait {
        getShareDir as private getConfiguredShareDir;
    }

    /**
     * The folder for files that outlive a cache clear and that several servers can share.
     * APP_SHARE_DIR names another one.
     */
    public function getShareDir(): ?string
    {
        return isset($_SERVER['APP_SHARE_DIR']) ? $this->getConfiguredShareDir() : $this->getProjectDir().'/var/share/'.$this->environment;
    }

    /**
     * @return list<string> An array of allowed values for APP_ENV
     */
    private function getAllowedEnvs(): array
    {
        return ['prod', 'dev', 'test', 'behat'];
    }
}
