# variant3.py <original> <target> <recognize|committed|snapshot|lock>: for the trial only
import sys
s=open(sys.argv[1]).read(); v=sys.argv[3]
def r(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a); s=s.replace(a,b)
r("                $this->endTransaction();\n                if (!$this->hadToGiveUp($e)","                file_put_contents(getenv('TRIES'), ($e instanceof DriverException ? $e->getCode() : $e::class) . ' at try ' . $attempt . \"\\n\", FILE_APPEND);\n                $this->endTransaction();\n                if (!$this->hadToGiveUp($e)")
begin="            $this->connection->beginTransaction();\n            try {\n                $change();\n                $this->connection->commit();\n\n                return;\n"
helper='''    private ?bool $hasSnapshotIsolation = null;

    private function hasSnapshotIsolation(): bool
    {
        if ($this->hasSnapshotIsolation === null) {
            $variable = $this->connection->getDatabasePlatform() instanceof AbstractMySQLPlatform
                ? $this->connection->fetchNumeric("SHOW VARIABLES LIKE 'innodb_snapshot_isolation'") : false;
            $this->hasSnapshotIsolation = $variable !== false && $variable[1] === 'ON';
        }

        return $this->hasSnapshotIsolation;
    }

    private function hadToGiveUp('''
if v!='recognize': r("    private function hadToGiveUp(",helper)
if v=='committed':
    r(begin,"            if ($this->hasSnapshotIsolation()) {\n                // For the next transaction only\n                $this->connection->executeStatement('SET TRANSACTION ISOLATION LEVEL READ COMMITTED');\n            }\n"+begin)
if v=='snapshot':
    i=s.index("    private function inTransaction(Closure $change): void"); 
    r("        for ($attempt = 1; ; ++$attempt) {\n            $this->connection->beginTransaction();","        $isSwitchedOff = $this->hasSnapshotIsolation();\n        if ($isSwitchedOff) {\n            $this->connection->executeStatement('SET SESSION innodb_snapshot_isolation = OFF');\n        }\n        try {\n            $this->repeat($change);\n        } finally {\n            if ($isSwitchedOff) {\n                $this->connection->executeStatement('SET SESSION innodb_snapshot_isolation = ON');\n            }\n        }\n    }\n\n    private function repeat(Closure $change): void\n    {\n        for ($attempt = 1; ; ++$attempt) {\n            $this->connection->beginTransaction();")
if v=='lock':
    r("            // Remove previously indexed content if exists to avoid keeping in index removed field values\n            $this->removeWords($fullTextData->id);\n","")
    r("            $wordIDArray = $this->buildWordIDArray(array_keys($indexArrayOnlyWords));","            $this->lockWords($this->oldWords, array_keys($indexArrayOnlyWords));\n            $this->removeWords($fullTextData->id);\n            $wordIDArray = $this->buildWordIDArray(array_keys($indexArrayOnlyWords));")
    r("    private function hadToGiveUp(",'''    /** @var list<string> */
    private array $oldWords = [];

    private function readOldWords(int $contentId): void
    {
        $this->oldWords = $this->connection->fetchFirstColumn(
            'SELECT DISTINCT w.word FROM ibexa_search_word w JOIN ibexa_search_object_word_link l ON l.word_id = w.id WHERE l.contentobject_id = ?',
            [$contentId]
        );
    }

    /** The first statement of the transaction, so that no older view of the rows exists */
    private function lockWords(array $old, array $new): void
    {
        $words = array_values(array_unique(array_map('strval', array_merge($old, $new))));
        sort($words, SORT_STRING);
        if ($words !== []) {
            $this->connection->fetchAllAssociative(
                'SELECT id FROM ibexa_search_word WHERE word IN (?) ORDER BY word FOR UPDATE',
                [$words],
                [\\Doctrine\\DBAL\\ArrayParameterType::STRING]
            );
        }
    }

    private function hadToGiveUp(''')
    r("        $this->inTransaction(function () use ($fullTextData): void {","        $this->inTransaction(function () use ($fullTextData): void {\n            // trial: index")
    r(begin,"            if ($this->contentId !== 0) {\n                $this->readOldWords($this->contentId);\n            }\n"+begin)
    r("    private array $oldWords = [];","    private array $oldWords = [];\n    private int $contentId = 0;")
    r("        $this->inTransaction(function () use ($fullTextData): void {\n            // trial: index","        $this->contentId = (int)$fullTextData->id;\n        $this->inTransaction(function () use ($fullTextData): void {")
    r("            $this->removeWords((int)$contentId);","            $this->lockWords($this->oldWords, []);\n            $this->removeWords((int)$contentId);")
    r("        $this->inTransaction(function () use ($contentId): void {","        $this->contentId = (int)$contentId;\n        $this->inTransaction(function () use ($contentId): void {")
open(sys.argv[2],'w').write(s)
