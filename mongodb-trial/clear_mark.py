"""Lets Exponential clear the mark of a stored row on MongoDB too, as it does on SQL. Only for the trial."""
import sys

path = sys.argv[1]
with open(path) as file:
    lines = file.read().split("\n")
start = next(i for i, line in enumerate(lines) if "function storeObjectRow(" in line)
mongo = next(i for i in range(start, len(lines)) if "if ( $db->databaseName() === 'mongo' )" in lines[i])
end = next(i for i in range(mongo, len(lines)) if lines[i] == "            return;")
lines.insert(end, "            $obj->setHasDirtyData( false );")
with open(path, "w") as file:
    file.write("\n".join(lines))
print("\n".join(lines[end - 4:end + 3]))
