<?php

declare(strict_types=1);

namespace App\Trial;

use Netgen\Layouts\API\Service\LayoutResolverService;
use Netgen\Layouts\API\Service\LayoutService;
use Netgen\Layouts\Layout\Registry\LayoutTypeRegistry;
use Symfony\Component\Console\Attribute\AsCommand;
use Symfony\Component\Console\Command\Command;
use Symfony\Component\Console\Input\InputInterface;
use Symfony\Component\Console\Output\OutputInterface;
use Symfony\Component\Uid\Uuid;

#[AsCommand('trial:layout')]
final class LayoutTrialCommand extends Command
{
    public function __construct(
        private readonly LayoutService $layouts,
        private readonly LayoutResolverService $rules,
        private readonly LayoutTypeRegistry $types,
    ) {
        parent::__construct();
    }

    protected function execute(InputInterface $input, OutputInterface $output): int
    {
        $root = $this->rules->loadRuleGroup(Uuid::fromString('00000000-0000-0000-0000-000000000000'));
        $types = $this->types->getLayoutTypes(true);
        $layout = $this->layouts->publishLayout(
            $this->layouts->createLayout($this->layouts->newLayoutCreateStruct(reset($types), 'Trial', 'en')),
        );
        $struct = $this->rules->newRuleCreateStruct();
        $struct->layoutId = $layout->id;
        $rule = $this->rules->createRule($struct, $root);
        $target = $this->rules->newTargetCreateStruct('path_info');
        $target->value = '/trial';
        $this->rules->addTarget($rule, $target);
        $this->rules->publishRule($rule);
        foreach ($this->rules->matchRules($root, 'path_info', '/trial') as $match) {
            if ((string) $match->layout?->id === (string) $layout->id) {
                $output->writeln('PASS layout: created, published and mapped in the group ' . $root->name);

                return self::SUCCESS;
            }
        }
        $output->writeln('FAIL layout: the rule does not match');

        return self::FAILURE;
    }
}
