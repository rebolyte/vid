import { dlopen } from "bun:ffi"

const db = dlopen("/usr/lib/libsqlite3.dylib", {
    sqlite3_libversion_number: { args: [], returns: "i32" }
})

console.log(db.symbols.sqlite3_libversion_number())
db.close()
