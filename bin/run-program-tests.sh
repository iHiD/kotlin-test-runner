#! /bin/sh

# Synopsis:
# Test bin/build-program.sh and bin/run-program.sh. Each program in program-tests/
# is copied to a temporary folder and built there, then run with a stand-in for
# the caller on the other end of the two named pipes.

# Output:
# Outputs what differs from the expected calls, output and exit codes.

# Example:
# ./bin/run-program-tests.sh

exit_code=0
work_dir=$(mktemp -d)
programs_dir=$(mktemp -d)
events_dir=$(mktemp -d)
cp -R program-tests/. "${programs_dir}"

# Runs a program, records each line it sends, and answers each one with the given reply.
# $1: program folder, $2: reply to each call
run_program() {
    rm -rf "${work_dir:?}"/*
    mkfifo "${work_dir}/calls" "${work_dir}/replies"
    : > "${work_dir}/received"

    INTEROP_CALLS="${work_dir}/calls" INTEROP_REPLIES="${work_dir}/replies" \
        bin/run-program.sh "$1" > "${work_dir}/output" 2>&1 &
    program=$!

    # A program that never opens the pipes would leave these opens waiting, so they run in the background.
    (
        exec 3< "${work_dir}/calls" 4> "${work_dir}/replies"
        while IFS= read -r call <&3; do
            # An event can hold a backslash, which echo in some shells would turn into a character.
            printf "%s\n" "${call}" >> "${work_dir}/received"
            case "${call}" in @*) continue ;; esac
            case "${call}" in
                program_started*) printf 'ok\n' >&4 ;;
                *) printf '%b\n' "$2" >&4 ;;
            esac
        done
    ) &
    caller=$!

    wait "${program}"
    program_exit_code=$?
    kill "${caller}" 2> /dev/null
    wait "${caller}" 2> /dev/null
}

# Builds a program, and records every event the build sends in build-events.
# $1: program folder
build_program() {
    if [ -p "${events_dir}/build-calls" ]; then rm "${events_dir}/build-calls"; fi
    mkfifo "${events_dir}/build-calls"
    cat "${events_dir}/build-calls" > "${events_dir}/build-events" &
    reader=$!
    # The build opens the pipe more than once, so this end stays open until it has finished, as the caller's does.
    exec 7> "${events_dir}/build-calls"
    INTEROP_CALLS="${events_dir}/build-calls" bin/build-program.sh "$1" > "${events_dir}/build-output" 2>&1
    build_exit_code=$?
    exec 7>&-
    wait "${reader}"
}

check() {
    if [ "$2" != "$3" ]; then
        echo "$1: expected '$3', got '$2'"
        exit_code=1
    fi
}

echo "maze: building"
bin/build-program.sh "${programs_dir}/maze" > "${work_dir}/build-output" 2>&1
check "maze: build exit code" "$?" 0
check "maze: build output" "$(cat "${work_dir}/build-output")" ""

echo "maze: comparing the calls to expected_calls.txt"
run_program "${programs_dir}/maze" 'ok\ttrue'
diff "${work_dir}/received" program-tests/maze/expected_calls.txt || exit_code=1
check "maze: exit code" "${program_exit_code}" 0
check "maze: output" "$(cat "${work_dir}/output")" "Finished"

echo "maze: a failed call stops the program"
run_program "${programs_dir}/maze" 'error\tYou walked into a wall'
check "maze, failed call: calls" "$(tr '\n\t' ', ' < "${work_dir}/received")" "@launched tests.results_per_test programs.stdout programs.executed_lines programs.structured_errors programs.stdout_per_line,@line_started 2,program_started 0,move 2,"
check "maze, failed call: exit code" "${program_exit_code}" 1

echo "maze: a done reply ends the program"
run_program "${programs_dir}/maze" 'done'
check "maze, done: calls" "$(tr '\n\t' ', ' < "${work_dir}/received")" "@launched tests.results_per_test programs.stdout programs.executed_lines programs.structured_errors programs.stdout_per_line,@line_started 2,program_started 0,move 2,"
check "maze, done: exit code" "${program_exit_code}" 0

echo "lines: building"
bin/build-program.sh "${programs_dir}/lines" > "${work_dir}/build-output" 2>&1
check "lines: build exit code" "$?" 0

echo "lines: comparing the lines, changes and calls to expected_calls.txt"
run_program "${programs_dir}/lines" 'ok'
diff "${work_dir}/received" program-tests/lines/expected_calls.txt || exit_code=1
check "lines: exit code" "${program_exit_code}" 0

echo "output: building"
bin/build-program.sh "${programs_dir}/output" > "${work_dir}/build-output" 2>&1
check "output: build exit code" "$?" 0

echo "output: comparing the prints and calls to expected_calls.txt"
run_program "${programs_dir}/output" 'ok'
diff "${work_dir}/received" program-tests/output/expected_calls.txt || exit_code=1
check "output: exit code" "${program_exit_code}" 0
check "output: output" "$(cat "${work_dir}/output")" "$(printf 'Starting\nmoved\na\tb\\c\nrr')"

echo "does-not-compile: the compiler's error and exit code come back from the build"
bin/build-program.sh "${programs_dir}/does-not-compile" > "${work_dir}/build-output" 2>&1
check "does-not-compile: build exit code" "$?" 1
grep -q "Main.kt:2:20: error: initializer type mismatch" "${work_dir}/build-output" || {
    echo "does-not-compile: the build's output has no compile error for line 2"
    cat "${work_dir}/build-output"
    exit_code=1
}

echo "does-not-compile: a program that was never built doesn't run"
run_program "${programs_dir}/does-not-compile" 'ok'
check "does-not-compile: exit code" "${program_exit_code}" 1
check "does-not-compile: calls" "$(cat "${work_dir}/received")" ""

echo "two-compile-errors: the build sends one event for each error"
build_program "${programs_dir}/two-compile-errors"
check "two-compile-errors: build exit code" "${build_exit_code}" 1
diff "${events_dir}/build-events" program-tests/two-compile-errors/expected_events.txt || exit_code=1

echo "exception: the run sends the exception and the places in Main.kt that were running"
build_program "${programs_dir}/exception"
check "exception: build exit code" "${build_exit_code}" 0
run_program "${programs_dir}/exception" 'ok'
check "exception: exit code" "${program_exit_code}" 1
diff "${work_dir}/received" program-tests/exception/expected_calls.txt || exit_code=1

rm -r "${work_dir}" "${programs_dir}" "${events_dir}"
exit ${exit_code}
