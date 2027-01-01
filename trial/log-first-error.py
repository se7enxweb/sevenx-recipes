#!/usr/bin/env python3
"""Adds logging to the word indexer of the installed core, and nothing else: log-first-error.py <project> <log file>."""
import sys

name = sys.argv[1] + '/vendor/se7enxweb/exponential-platform-dxp-core/src/lib/Search/Legacy/Content/WordIndexer/Gateway/DoctrineDatabase.php'
text = open(name).read()
old = '        } catch (Throwable $e) {\n            $this->connection->rollBack();\n'
assert text.count(old) == 3, text.count(old)
new = '''        } catch (Throwable $e) {
            file_put_contents('%s', sprintf("%%s process %%d, %%s(), level %%d, %%s: %%s\\n", date('H:i:s'), getmypid(), __FUNCTION__,
                $this->connection->getTransactionNestingLevel(), $e::class, $e->getMessage()), FILE_APPEND | LOCK_EX);
            $this->connection->rollBack();
''' % sys.argv[2]
open(name, 'w').write(text.replace(old, new))
print('LOGGING ADDED for this trial to the word indexer: the error before each rollback')
