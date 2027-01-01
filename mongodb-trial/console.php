<?php

declare(strict_types=1);

use Ibexa\Tests\Integration\SharedDatabase\MongoDbTrial\TrialKernel;
use Symfony\Bundle\FrameworkBundle\Console\Application;
use Symfony\Component\Console\Input\InputOption;

require_once dirname(__DIR__, 4) . '/vendor/autoload.php';

$_ENV['DATABASE_URL'] ??= (string)getenv('DATABASE_URL');
$application = new Application(new TrialKernel('test', true));
$application->getDefinition()->addOption(new InputOption('siteaccess', null, InputOption::VALUE_OPTIONAL));
$application->run();
