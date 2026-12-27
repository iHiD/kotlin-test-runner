# Output (`programs.stdout_per_line`)

For each print to `System.out`, the program sends a `stdout_written` event.
Its fields are the line of `Main.kt` that printed it and the text.
The line is empty when the print didn't come from `Main.kt`.
The caller then knows which calls each piece of output came between.
The text still goes to the program's output.

```
move	2
@stdout_written	3	moved\n
```

`bin/run-program.sh` starts the JVM with `stdout-per-line.jar` as an agent, built in the image from the runner's `stdout-per-line/` folder.
Before the program starts, the agent replaces `System.out` with a stream that sends each print as one event.
It takes the line from the innermost frame of `Main.kt` on the stack.

- `println`, `print` and the `System.out` methods each send one event, with all the text the call printed.
- Kotlin inlines `println`, `print` and functions such as `repeat` into the student's code, and numbers their lines past the end of `Main.kt`.
  The agent reads the class's SMAP to find the line of `Main.kt` that called them.
- A tab, a new line, a carriage return and a backslash in the text are escaped, so one print is always one line on the pipe.
- Output written to `System.err` sends no event.
