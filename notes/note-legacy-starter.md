### Projects made with 1.0.0.3 to 1.0.0.5: run these commands once

In these versions `composer install` and `composer update` skipped some commands with the notice "needs symfony/console to run". Run them once in the project folder, as the user the site runs as:

```bash
php bin/console bazinga:js-translation:dump public/assets --merge-domains
php bin/console assets:install --symlink --relative public
php bin/console ezpublish:legacy:assets_install --symlink --relative public
php bin/console ezpublish:legacybundles:install_extensions --relative
php bin/console ezpublish:legacy:script bin/php/ezpgenerateautoloads.php
php bin/console cache:clear
```

`ezpublish:legacy:assets_install` leaves folders in `public/` that hold files of their own as they are and names them.

Then replace the block `auto-scripts` in the project's `composer.json`, so that Composer runs the commands from now on. Lines you added yourself stay.

```json
"auto-scripts": {
    "bin/console bazinga:js-translation:dump public/assets --merge-domains": "php-script",
    "bin/console assets:install --symlink --relative %PUBLIC_DIR%": "php-script",
    "bin/console ezpublish:legacy:assets_install --symlink --relative %PUBLIC_DIR%": "php-script",
    "bin/console ezpublish:legacybundles:install_extensions --relative": "php-script",
    "bin/console cache:clear": "php-script"
}
```

New projects made with this release need none of this.
