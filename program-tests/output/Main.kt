fun step() {
    move()
    println("moved")
}

fun main() {
    println("Starting")
    step()
    print("a\t"); println("b\\c")
    repeat(2) { print("r") }
}
