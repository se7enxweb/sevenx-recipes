<?php

use Symfony\Component\DependencyInjection\Loader\Configurator\ContainerConfigurator;

// An example value in APP_SECRET counts as not set: the secret generated for this project is used
return static function (ContainerConfigurator $container): void {
    $example = hash('sha256', (string) ($_SERVER['APP_SECRET'] ?? '')) === '519e3ece10ca70b6627a96452aa2145231822d1dca281eb6a4a29a85aea71b3e';
    $container->parameters()->set('app_secret', $example ? '%env(APP_SECRET_GENERATED)%' : '%env(string:default:app_secret_generated:APP_SECRET)%');
};
