# variant.py: the corrections in the files of the template, without the setting of the runtime
import json,sys
K=sys.argv[1]
L="""// Messages of PHP about packages that are loaded before the error handler go to the log of PHP,
// not into the page or the output: there they would come first, and no session could start.
ini_set('display_errors', '0');

"""
for p,a in(('bin/console',"if (!is_dir("),('public/index.php',"require_once dirname(__DIR__)")):
    s=open(p).read(); assert a in s; open(p,'w').write(s.replace(a,L+a,1))
LINES={'level':"""        // PHP prints messages about deprecated code itself when it compiles a class, and the page would start with them.
        // The error handler still gets the others, so the log and the debug toolbar show them.
        error_reporting(error_reporting() & ~E_DEPRECATED);
""",'display':"""        // Messages of PHP go to its log, not into the page: PHP 8.4 with OPcache prints those about deprecated code
        // without calling the error handler, and no session could start. The debug toolbar shows all others.
        ini_set('display_errors', '0');
"""}
p='src/Kernel.php'; s=open(p).read(); a="    public function build(ContainerBuilder $container): void\n"; assert s.count(a)==1
open(p,'w').write(s.replace(a,"""    public function __construct(string $environment, bool $debug)
    {
        parent::__construct($environment, $debug);

"""+LINES[K]+"""    }

"""+a))
d=json.load(open('composer.json')); d['extra'].pop('runtime',None); json.dump(d,open('composer.json','w'),indent=4)
