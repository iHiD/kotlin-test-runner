#!/usr/bin/env sh

# Synopsis:
# Compile and run the program in a folder once.

# Arguments:
# $1: path to the folder that holds the program, with Main.kt as its entry file

# Environment:
# INTEROP_CALLS and INTEROP_REPLIES are the paths of two named pipes, set by the caller.
# The program inherits them, and its library uses them to talk to the caller.

# Output:
# The program's output, error output and exit code.
# If the program doesn't compile, the error output and exit code are the compiler's.

# Example:
# INTEROP_CALLS=/tmp/calls INTEROP_REPLIES=/tmp/replies ./bin/run-program.sh path/to/program/folder/

if [ $# -lt 1 ]
then
    echo "Usage:" >&2
    echo "./bin/run-program.sh path/to/program/folder/" >&2
    exit 1
fi

cd "$1" || exit 1

runner=/opt/test-runner
stdlib=$(cat ${runner}/fast/main.classpath)
classes=$(mktemp -d)
trap 'rm -r "${classes}"' EXIT

# The compiler runs in one JVM with the classpath and class data sharing archive of bin/run.sh,
# so the JVM doesn't load the compiler's classes from the jars. It starts no daemon.
# With colors on, the compiler unpacks a native library into /tmp and loads it.
java -Dkotlin.colors.enabled=false -XX:SharedArchiveFile=${runner}/fast/runner.jsa -Xlog:cds=off -Xlog:cds+dynamic=off \
    -cp "${runner}/autotest-runner.jar:$(cat ${runner}/fast/compiler.classpath)" \
    org.jetbrains.kotlin.cli.jvm.K2JVMCompiler -no-stdlib -cp "${stdlib}" -d "${classes}" "${PWD}" || exit $?

java -cp "${classes}:${stdlib}" MainKt
