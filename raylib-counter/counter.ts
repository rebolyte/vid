import { frame } from "vid"

let count = 0
while (true) {
    const action = frame(count)
    if (action < 0) break
    if (action === 1) count++
    if (action === 2) count = 0
}
