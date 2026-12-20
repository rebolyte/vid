import { App, Button, HStack, Text, VStack, textSetString } from "perry/ui"

let count = 0
const label = Text("Count: 0")

function update(value: number) {
    count = value
    textSetString(label, `Count: ${count}`)
}

App({
    title: "VID • Perry UI",
    width: 360,
    height: 200,
    body: VStack(16, [
        label,
        HStack(8, [
            Button("Increment", () => update(count + 1)),
            Button("Reset", () => update(0)),
        ]),
    ]),
})
