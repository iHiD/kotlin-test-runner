fun walk(count: Int): Int {
    var moved = 0
    for (i in 0 until count) {
        move()
        moved += 1
    }
    return moved
}

fun turnAround() {
    turnLeft()
    val facing = "back\tagain"
}

fun main() {
    var total = walk(2)
    turnAround()
    repeat(2) {
        total += 1
    }
    val seen = listOf(1, 2)
}
