# Program runs: `executed_lines`

When `bin/run-program.sh` runs a program built by `bin/build-program.sh`, the caller is told each line of `Main.kt` as it runs.
A caller can use the lines to play the run back one line at a time.

## The events

An event is one line on the calls pipe, made of fields separated by tabs.
The first field is `@` and the event's name.
An event gets no reply.
Calls and events share one pipe, so the caller reads them in the order they happened.

| Event | Fields | When |
|---|---|---|
| `@line_started` | The line | Before each line of `Main.kt` runs |
| `@variable_changed` | The line that made the change, the variable's name, its value | Once for each local variable or parameter that a line changed |
| `@lines_stopped` | The line | After 10,000 `@line_started` events |

- Inside a field, a tab is written `\t`, a new line `\n`, a carriage return `\r` and a backslash `\\`.
- The changes a line made are sent before the next `@line_started` of the same function call, or before the function returns.
  So a change made by a function's last line arrives before the function returns.
- If a line calls a function and then sets a variable from the result, the change arrives after the called function's lines, and it names the calling line.
- A function's parameters are sent as changes on the function's first line, straight after its `@line_started`.
  The parameter of a lambda, such as `it`, is sent on the lambda's first line each time it runs.
- No event carries a depth.
- Each value is text, cut at 100 characters.
  A string shows as `"maze"`, a `Char` as `'a'`, a list as `[1, 2]`, and a lambda as `<lambda>`.
  A data class shows as Kotlin prints it, and an object of the student's own class with no `toString` shows its fields, as `Robot { position = 3 }`.
- After `@lines_stopped` the program carries on with no more line or variable events, and its calls still reach the caller.

For example, `program-tests/lines/Main.kt` sends the lines in `program-tests/lines/expected_calls.txt`.
In this part of it, line 16 is `var total = walk(2)`, and lines 2 to 7 are `walk`:

```
@line_started	16
@line_started	2
@variable_changed	2	count	2
@variable_changed	2	moved	0
@line_started	3
@variable_changed	3	i	0
@line_started	4
program_started	0
move	4
@line_started	5
@variable_changed	5	moved	1
...
@line_started	7
@variable_changed	16	total	2
```

## How it works

`bin/build-program.sh` compiles the program, then runs the rewriter in `line-trace.jar` on the classes from `Main.kt`, which inserts the calls that report each line.
`bin/run-program.sh` puts the jar on the classpath, because the rewritten classes call it.
[line-trace/README.md](../../line-trace/README.md) says how the rewriter works.
The Dockerfile builds the jar from `line-trace/` in a stage of its own.

Kotlin copies an inline function, such as `repeat`, into the code that calls it.
The lines of the lambda passed to it are traced, and the lines of the inline function itself are left out.

## What it leaves out

- Only `Main.kt` is traced.
  Other files run untraced.
- A property is not a local variable, so a change to a property, or to a top-level `var`, shows no change on that line.
  The change shows on the caller's line if the caller holds the object in a variable.
- A variable that goes out of scope on the line that sets it, such as one declared on the last line of a block, isn't sent.
- The closing `}` of a lambda can run as a line of its own.
- When a `for` loop ends, its variable can show one more change, to the value that ended the loop, such as `i` becoming 2 after `for (i in 0 until 2)`.
- Several statements on one line make one `@line_started`.
- A variable with a name that starts with `_` is left out, and so are the compiler's own variables, which have a `$` in their names.
- Events from two threads would mix.
  This has not been tried.

## What it costs

These were measured in the image on a Mac while other images were building, so they vary a lot from run to run.

- The rewriter adds about 0.15 seconds to the build, on top of 3.5 to 5.5 seconds for the compiler.
- A short program runs about 0.03 seconds slower.
- A full trace of 10,000 lines adds roughly 0.1 to 0.2 seconds.
