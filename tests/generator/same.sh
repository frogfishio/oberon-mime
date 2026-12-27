#!/bin/sh
# same.sh PROGRAM FOLDER: the stored test program is the one that the generator writes.
"$1" >"$2/Main.ob" && cmp "$2/Main.ob" tests/oracle/src/Main.ob
