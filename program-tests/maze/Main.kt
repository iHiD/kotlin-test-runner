fun main() {
    move()
    turnLeft()
    if (canMove()) {
        move()
    }
    println("Finished")
}
