# variant.py <original> <target> <recognize|committed|snapshot>: for the trial only
import sys
s=open(sys.argv[1]).read(); v=sys.argv[3]
a="            $this->connection->beginTransaction();\n            try {\n                $change();"
assert s.count(a)==1
before={'recognize':'','committed':"            $this->connection->executeStatement('SET TRANSACTION ISOLATION LEVEL READ COMMITTED');\n",
 'snapshot':"            $this->connection->executeStatement('SET SESSION innodb_snapshot_isolation = OFF');\n"}[v]
s=s.replace(a,before+a)
b="                $this->endTransaction();\n                if (!$this->hadToGiveUp($e)"
assert s.count(b)==1
s=s.replace(b,"                file_put_contents(getenv('TRIES'), ($e->getPrevious()?->getCode() ?? 0) . ' try ' . $attempt . \"\\n\", FILE_APPEND);\n"+b)
open(sys.argv[2],'w').write(s)
