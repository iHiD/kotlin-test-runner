fun first(steps: IntArray): Int {
    return steps[3]
}

fun count(steps: IntArray): Int {
    return first(steps) + 1
}

fun main() {
    move()
    println(count(intArrayOf(1, 2)))
}
