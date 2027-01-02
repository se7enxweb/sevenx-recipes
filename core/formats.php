<?php // pictures of several kinds through the filters of the project, as the image variations use them
ini_set('memory_limit', '-1'); require 'vendor/autoload.php'; if (!class_exists('AppKernel')) { require 'app/AppKernel.php'; }
$kernel = new AppKernel('dev', true); $kernel->boot(); $c = $kernel->getContainer();
echo '   driver ', get_class($c->get('liip_imagine')), ', webp in gd: ', (gd_info()['WebP Support'] ?? false) ? 'yes' : 'no', ', imagick: ', extension_loaded('imagick') ? 'yes' : 'no', "\n";
function out($im, $f, $q = 90) { ob_start(); $f === 'jpg' ? imagejpeg($im, null, $q) : ($f === 'png' ? imagepng($im) : ($f === 'webp' ? imagewebp($im, null, $q) : imagegif($im))); return ob_get_clean(); }
// left third red, middle green, right blue: a crop from the center keeps green in the middle and the same share of both others
function pic($w, $h) { $im = imagecreatetruecolor($w, $h); foreach ([[220, 20, 20], [20, 200, 20], [20, 20, 220]] as $i => $x) { imagefilledrectangle($im, (int)($i * $w / 3), 0, (int)(($i + 1) * $w / 3) - 1, $h, imagecolorallocate($im, ...$x)); } return $im; }
$t = pic(1600, 1200); imagealphablending($t, false); imagesavealpha($t, true); imagefilledrectangle($t, 0, 0, 1599, 400, imagecolorallocatealpha($t, 0, 0, 0, 127));
$jpg = out(pic(1600, 1200), 'jpg'); $exif = "Exif\0\0MM\0*\0\0\0\x08\0\x01\x01\x12\0\x03\0\0\0\x01\0\x06\0\0\0\0\0\0";
$src = ['jpg' => [$jpg, 'image/jpeg', 0], 'png' => [out(pic(1600, 1200), 'png'), 'image/png', 0], 'png, transparent' => [out($t, 'png'), 'image/png', 1], 'webp' => [out(pic(1600, 1200), 'webp'), 'image/webp', 0], 'webp, transparent' => [out($t, 'webp'), 'image/webp', 1],
 'gif' => [out(pic(1600, 1200), 'gif'), 'image/gif', 0], 'jpg, portrait' => [out(pic(1200, 1600), 'jpg'), 'image/jpeg', 0], 'jpg, turned by EXIF' => [substr($jpg, 0, 2) . "\xFF\xE1" . pack('n', strlen($exif) + 2) . $exif . substr($jpg, 2), 'image/jpeg', 0]];
$want = ['i480' => [480, null], 'i770_16-9' => [770, 433], 'large' => [null, null]]; $bad = 0;
$fm = $c->get('liip_imagine.filter.manager');
foreach ($src as $n => [$data, $mime, $alpha]) { foreach ($want as $alias => [$w, $h]) { try {
    $ext = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp', 'image/gif' => 'gif'][$mime];
    $r = $fm->applyFilter(new Liip\ImagineBundle\Model\Binary($data, $mime, $ext), $alias); $s = getimagesizefromstring($r->getContent()); $im = imagecreatefromstring($r->getContent());
    if (!imageistruecolor($im)) { imagepalettetotruecolor($im); } $a = (imagecolorat($im, (int)($s[0] / 2), 2) >> 24) & 0x7F; $p = imagecolorsforindex($im, imagecolorat($im, (int)($s[0] / 2), (int)($s[1] * .8)));
    $ok = $s['mime'] === $mime && ($w === null || $s[0] === $w) && ($h === null || $s[1] === $h) && ($alpha ? $a > 100 : $a === 0) && $p['green'] > 150 && $p['red'] < 90;
    $bad += $ok ? 0 : 1; echo $ok ? '   ok  ' : '   NOT ', "$n, $alias: {$s[0]} x {$s[1]}, {$s['mime']}, ", strlen($r->getContent()), ' bytes', $alpha ? ", transparent: " . ($a > 100 ? 'yes' : 'no') : '', "\n";
  } catch (Throwable $e) { ++$bad; echo "   NOT $n, $alias: ", get_class($e), ': ', substr($e->getMessage(), 0, 160), "\n"; } } }
echo "   $bad not as expected\n"; exit($bad ? 1 : 0);
