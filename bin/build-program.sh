#!/usr/bin/env sh

# Synopsis:
# Compile the program in a folder, so that bin/run-program.sh can run it.

# Arguments:
# $1: path to the folder that holds the program, with Main.kt as its entry file

# Output:
# Writes the compiled classes to the classes folder inside the program's folder.
# The output, error output and exit code are the compiler's.

# Example:
# ./bin/build-program.sh path/to/program/folder/

if [ $# -lt 1 ]
then
    echo "Usage:" >&2
    echo "./bin/build-program.sh path/to/program/folder/" >&2
    exit 1
fi

if [ -n "${INTEROP_CALLS:-}" ]; then
    printf '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\n' > "${INTEROP_CALLS}"
fi

cd "$1" || exit 1

runner=/opt/test-runner

# The compiler runs in one JVM with the classpath and class data sharing archive of bin/run.sh,
# so the JVM doesn't load the compiler's classes from the jars. It starts no daemon.
# With colors on, the compiler unpacks a native library into /tmp and loads it.
java -Dkotlin.colors.enabled=false -XX:SharedArchiveFile=${runner}/fast/runner.jsa -Xlog:cds=off -Xlog:cds+dynamic=off \
    -cp "${runner}/autotest-runner.jar:$(cat ${runner}/fast/compiler.classpath)" \
    org.jetbrains.kotlin.cli.jvm.K2JVMCompiler -no-stdlib -cp "$(cat ${runner}/fast/main.classpath)" -d classes "${PWD}" || exit $?

# The classes from Main.kt are rewritten to report each line they run (see docs/programs/executed_lines.md).
exec java -XX:TieredStopAtLevel=1 -cp "${runner}/line-trace.jar" linetrace.Rewriter Main.kt classes "$(cat ${runner}/fast/main.classpath)"
