#!/usr/bin/env bash
# mail.sh <template folder>: what happens to a mail without MAILER_DSN, and with null://null; nothing leaves the machine
set -eu; T=$1; cd "$RUNNER_TEMP"; n=$(python3 -c "import json;print(json.load(open('$T/composer.json'))['name'])")
composer create-project "$n" p 99.0.0 --repository="{\"type\":\"path\",\"url\":\"$T\",\"options\":{\"symlink\":false,\"versions\":{\"$n\":\"99.0.0\"}}}" -n --no-progress --no-ansi > c.log 2>&1 || { grep -vE '^ *$|^  - ' c.log | tail -15 | cut -c1-240; exit 1; }
cd p; composer show egulias/email-validator > /dev/null 2>&1 && echo "email-validator: there" || { echo "email-validator: added for this test"; composer require egulias/email-validator --no-scripts -n --no-progress > ../ev.log 2>&1 || { tail -5 ../ev.log; exit 1; }; }
mkdir -p src/Command; cat > src/Command/MailProbeCommand.php <<'Y'
<?php
namespace App\Command;
use Symfony\Component\Console\Command\Command;
use Symfony\Component\Console\Input\InputInterface;
use Symfony\Component\Console\Output\OutputInterface;
use Symfony\Component\Mailer\Transport\TransportInterface;
use Symfony\Component\Mime\Email;
#[\Symfony\Component\Console\Attribute\AsCommand(name: 'app:mail-probe')]
class MailProbeCommand extends Command
{
    private $t;
    public function __construct(TransportInterface $t) { $this->t = $t; parent::__construct(); }
    protected function execute(InputInterface $input, OutputInterface $output): int
    {
        $this->t->send((new Email())->from('a@example.org')->to('b@example.org')->subject('t')->text('t'));
        $n = (string) $this->t;
        if ($this->t instanceof \Symfony\Component\Mailer\Transport\Transports) { // names only its group; the transports are inside
            $q = new \ReflectionProperty($this->t, 'transports'); $n = implode(' + ', array_map('strval', iterator_to_array((function ($x) { yield from $x; })($q->getValue($this->t)))));
        }
        $output->writeln('ACCEPTED BY '.$n);
        return 0;
    }
}
Y
printf 'services:\n    App\\Command\\MailProbeCommand: {autowire: true, autoconfigure: true}\n' > config/packages/zz_mail_probe.yaml
base(){ printf 'APP_SECRET=%s\nDATABASE_URL="sqlite:///%%kernel.project_dir%%/var/data.db"\n' "$(openssl rand -hex 32)" > .env.local; cat .env.local > .env.test.local; }
bad=0
probe(){ # environment, mark, pattern expected, exit expected
 rm -rf var/cache; c=0; env -u MAILER_DSN APP_ENV=$1 APP_DEBUG=0 php bin/console app:mail-probe --no-ansi > ../m 2>&1 || c=$?
 r=$(grep -oE 'ACCEPTED BY [a-z]+://[a-z]*|Environment variable not found: "[A-Z_]+"' ../m | head -1); echo "$1, $2: exit $c, ${r:-other: $(grep -vE '^ *$' ../m | head -3 | tr '\n' ' ' | cut -c1-260)}"
 echo "$r" | grep -qF "$3" && { [ "$4" = 0 ] && [ $c = 0 ] || { [ "$4" != 0 ] && [ $c != 0 ]; }; } || bad=1; }
echo "MAILER_DSN in the committed or written files: $(grep -lE '^MAILER_DSN=' .env .env.dev .env.test .env.prod 2>/dev/null | tr '\n' ' ')"
base; probe dev "MAILER_DSN not set" 'ACCEPTED BY null://' 0; probe test "MAILER_DSN not set" 'ACCEPTED BY null://' 0; probe prod "MAILER_DSN not set" 'Environment variable not found: "MAILER_DSN"' 1
echo 'MAILER_DSN=null://null' >> .env.local; probe prod "MAILER_DSN is null://null" 'ACCEPTED BY null://' 0
exit $bad
