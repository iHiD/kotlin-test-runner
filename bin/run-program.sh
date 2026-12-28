#!/usr/bin/env sh

# Synopsis:
# Run the program in a folder once, after bin/build-program.sh has compiled it.

# Arguments:
# $1: path to the folder that holds the program

# Environment:
# INTEROP_CALLS and INTEROP_REPLIES are the paths of two named pipes, set by the caller.
# The program inherits them, and its library uses them to talk to the caller.

# Output:
# The program's output, error output and exit code.
# If the program stops with an exception that nothing caught, the script also sends an error_raised event
# to the caller, then an error_frame_added event for each place in Main.kt that was running.

# Example:
# INTEROP_CALLS=/tmp/calls INTEROP_REPLIES=/tmp/replies ./bin/run-program.sh path/to/program/folder/

if [ $# -lt 1 ]
then
    echo "Usage:" >&2
    echo "./bin/run-program.sh path/to/program/folder/" >&2
    exit 1
fi

# The program inherits this open end of the calls pipe, so a caller that reads
# the pipe until it closes also reads the program's calls.
if [ -n "${INTEROP_CALLS:-}" ]; then
    exec 9> "${INTEROP_CALLS}"
    printf '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\tprograms.structured_errors\tprograms.stdout_per_line\n' >&9
fi

runner_dir=$(cd "$(dirname "$0")/.." && pwd)

cd "$1" || exit 1

if [ ! -f classes/MainKt.class ]
then
    echo "This folder has no compiled program. Run bin/build-program.sh on it first." >&2
    exit 1
fi

# The program's error output goes through a file, so an exception that nothing caught can be read from it.
# Only the end of a long error output is kept. When the caller stops the program with TERM,
# this script and the tail outlive it, so what the program wrote still reaches the error output.
error_output=$(mktemp)
exit_code_file=$(mktemp)
trap true TERM
{
    { java -javaagent:/opt/test-runner/stdout-per-line.jar=Main.kt -cp "classes:/opt/test-runner/line-trace.jar:$(cat /opt/test-runner/fast/main.classpath)" MainKt; echo $? > "${exit_code_file}"; } 2>&1 1>&3 3>&- |
        (trap '' TERM; exec tail -c 1048576 > "${error_output}")
} 3>&1
exit_code=$(cat "${exit_code_file}")
cat "${error_output}" >&2

if [ -n "${exit_code}" ] && [ "${exit_code}" -ne 0 ] && [ -n "${INTEROP_CALLS:-}" ]; then
    awk -v mode=runtime -v entry=Main.kt -v class=MainKt -f "${runner_dir}/bin/program_errors.awk" "${error_output}" >&9
fi
rm "${error_output}" "${exit_code_file}"
exit "${exit_code:-143}"
