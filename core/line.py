s=open('config/bundles.php').read(); k="    Ibexa\\Bundle\\RepositoryInstaller\\IbexaRepositoryInstallerBundle::class"; assert s.count(k)==1
open('config/bundles.php','w').write(s.replace(k,"    Ibexa\\Bundle\\DoctrineMigrations\\IbexaDoctrineMigrationsBundle::class => ['all' => true],\n"+k))
