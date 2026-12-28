fun move() {
    Interop.exec("move")
}

fun turnLeft() {
    Interop.exec("turn_left")
}

fun turnRight() {
    Interop.exec("turn_right")
}

fun canMove(): Boolean =
    Interop.exec("can_move") == "true"

fun canTurnLeft(): Boolean =
    Interop.exec("can_turn_left") == "true"

fun canTurnRight(): Boolean =
    Interop.exec("can_turn_right") == "true"
