<?php

namespace App\PlatformMigration;

use Doctrine\DBAL\Schema\Schema;
use Ibexa\Contracts\DoctrineMigrations\Migrations\AbstractSqlMigration;
use Ibexa\Contracts\DoctrineMigrations\Migrations\IbexaMigrationInterface;

final class CreateTrialNotes extends AbstractSqlMigration implements IbexaMigrationInterface
{
    public static function getTargetVersion(): string
    {
        return '5.0.12';
    }

    public static function getCreationDate(): \DateTimeInterface
    {
        return new \DateTimeImmutable('2027-01-15 00:00:00');
    }

    public function up(Schema $schema): void
    {
        $this->addSql('CREATE TABLE trial_note (id INTEGER NOT NULL, text VARCHAR(100), PRIMARY KEY (id))');
        $this->addSql("INSERT INTO trial_note (id, text) VALUES (1, 'platform')");
    }
}
