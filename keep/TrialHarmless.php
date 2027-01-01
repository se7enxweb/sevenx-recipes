<?php // every configured tag is rendered with and without values that have no definition; the page must be the same
namespace App\Command;
use Symfony\Component\Console\Command\Command; use Symfony\Component\Console\Input\InputInterface; use Symfony\Component\Console\Output\OutputInterface; use Symfony\Component\DependencyInjection\ParameterBag\ParameterBagInterface; use Twig\Environment;
class TrialHarmless extends Command
{
    protected static $defaultName = 'trial:harmless'; private $twig; private $bag;
    public function __construct(Environment $twig, ParameterBagInterface $bag) { parent::__construct('trial:harmless'); $this->twig = $twig; $this->bag = $bag; }
    protected function execute(InputInterface $input, OutputInterface $output): int
    {
        $tags = $this->bag->get('ibexa.field_type.richtext.custom_tags'); $t = $this->twig->createTemplate('{{ x|ibexa_richtext_to_html5 }}'); $c = ['same' => 0, 'different' => 0, 'not rendered' => 0, 'printed escaped' => 0, 'printed unescaped' => 0, 'inline' => 0]; $why = [];
        foreach ($tags as $name => $tag) {
            $own = $tag['attributes'] ?? []; $v = ''; foreach ($own as $k => $a) { $d = $a['default_value'] ?? null; if (is_scalar($d) && (string) $d !== '') { $v .= '<ezvalue key="' . htmlspecialchars($k) . '">' . htmlspecialchars((string) $d, ENT_XML1) . '</ezvalue>'; } }
            $x = ''; foreach (['name', 'content', 'align', 'id', 'params', 'type', 'template', 'is_inline', 'app', '_self', 'former', 'zz_html'] as $k) { if (!isset($own[$k])) { $x .= '<ezvalue key="' . $k . '">MARK7&quot;&gt;&lt;script&gt;alert(7)&lt;/script&gt;</ezvalue>'; } }
            $in = !empty($tag['is_inline']); $c['inline'] += (int) $in; $r = [];
            foreach ([$v, $v . $x] as $i => $values) {
                $e = $in ? 'eztemplateinline' : 'eztemplate'; $body = "<$e name=\"" . htmlspecialchars($name) . '" ezxhtml:align="right"><ezcontent>' . ($in ? 'Text inside' : '<para>Text inside</para>') . "</ezcontent><ezconfig>$values</ezconfig></$e>"; $d = new \DOMDocument(); $d->loadXML('<?xml version="1.0" encoding="UTF-8"?><section xmlns="http://docbook.org/ns/docbook" xmlns:xlink="http://www.w3.org/1999/xlink" xmlns:ezxhtml="http://ez.no/xmlns/ezpublish/docbook/xhtml" xmlns:ezcustom="http://ez.no/xmlns/ezpublish/docbook/custom" version="5.0-variant ezpublish-1.0">' . ($in ? "<para>$body</para>" : $body) . '</section>');
                try { $r[$i] = preg_replace('~<link rel="stylesheet"[^>]*>|<script src="[^"]*" defer></script>~', '', $t->render(['x' => $d])); $r[$i] = preg_replace('~-\d+\b|\b[0-9a-f]{6,}\b~', '-N', $r[$i]); } catch (\Throwable $z) { $r[$i] = null; $why[get_class($z) . ': ' . substr($z->getMessage(), 0, 120)] = ($why[get_class($z) . ': ' . substr($z->getMessage(), 0, 120)] ?? 0) + 1; }
            }
            if ($r[1] !== null && strpos($r[1], 'MARK7') !== false) { $raw = strpos($r[1], 'MARK7"') !== false || strpos($r[1], '<script>alert(7)') !== false; ++$c[$raw ? 'printed unescaped' : 'printed escaped']; $output->writeln("  the value is printed " . ($raw ? 'UNESCAPED' : 'escaped') . " by $name: " . json_encode(substr($r[1], max(0, strpos($r[1], 'MARK7') - 40), 130))); }
            $k = $r[0] === null || $r[1] === null || trim($r[0]) === '' ? 'not rendered' : ($r[0] === $r[1] ? 'same' : 'different'); ++$c[$k];
            if ($k !== 'same' && $c[$k] < 6) { for ($i = 0; $i < strlen((string) $r[0]) && ($r[0][$i] ?? '') === ($r[1][$i] ?? ''); ++$i); $output->writeln("  $k: $name | " . substr((string) $r[0], max(0, $i - 40), 120) . ' | ' . substr((string) $r[1], max(0, $i - 40), 120)); }
        }
        foreach ($why as $m => $n) { $output->writeln("  not rendered, $n times: $m"); }
        $output->writeln('  TAGS ' . count($tags) . ' ' . json_encode($c)); return $c['different'] - $c['printed escaped'] || $c['printed escaped'] > 1 || $c['printed unescaped'] || !$c['same'] ? 1 : 0;
    }
}
