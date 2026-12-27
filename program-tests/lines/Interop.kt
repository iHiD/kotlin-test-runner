import java.io.BufferedReader
import java.io.FileReader
import java.io.FileWriter
import kotlin.system.exitProcess

object Interop {
    private val calls = FileWriter(System.getenv("INTEROP_CALLS"))
    private val replies = BufferedReader(FileReader(System.getenv("INTEROP_REPLIES")))

    init {
        send("program_started", 0)
    }

    fun exec(name: String, vararg args: Any): String =
        // Two frames up is the student's code: it called the generated function, which called this.
        send(name, Throwable().stackTrace[2].lineNumber, *args)

    private fun send(name: String, line: Int, vararg args: Any): String {
        calls.write((listOf(name, line) + args).joinToString("\t") + "\n")
        calls.flush()

        val reply = (replies.readLine() ?: "").split("\t", limit = 2)
        if (reply[0] != "ok") {
            System.out.flush()
            exitProcess(if (reply[0] == "done") 0 else 1)
        }
        return reply.getOrElse(1) { "" }
    }
}
