#include <sqlite3.h>
#include <stdio.h>

static sqlite3 *db;
int directory_open(const char *path) {
    if (sqlite3_open(path, &db) != SQLITE_OK) return 0;
    return sqlite3_exec(db, "CREATE TABLE IF NOT EXISTS contacts("
        "name TEXT PRIMARY KEY COLLATE NOCASE, email TEXT NOT NULL)", NULL, NULL, NULL) == SQLITE_OK;
}
void directory_close(void) { sqlite3_close(db); }
int directory_save(const char *name, const char *email) {
    sqlite3_stmt *s = NULL;
    const char *sql = "INSERT INTO contacts(name,email) VALUES(?,?) "
        "ON CONFLICT(name) DO UPDATE SET email=excluded.email";
    int ok = sqlite3_prepare_v2(db,sql,-1,&s,NULL)==SQLITE_OK &&
        sqlite3_bind_text(s,1,name,-1,SQLITE_TRANSIENT)==SQLITE_OK &&
        sqlite3_bind_text(s,2,email,-1,SQLITE_TRANSIENT)==SQLITE_OK &&
        sqlite3_step(s)==SQLITE_DONE;
    sqlite3_finalize(s);
    return ok;
}
int directory_find(const char *name, char *out, size_t capacity) {
    sqlite3_stmt *s = NULL;
    int found = -1;
    if (sqlite3_prepare_v2(db,"SELECT email FROM contacts WHERE name=?",-1,&s,NULL)==SQLITE_OK &&
        sqlite3_bind_text(s,1,name,-1,SQLITE_TRANSIENT)==SQLITE_OK) {
        int rc=sqlite3_step(s);
        if (rc==SQLITE_ROW) found=snprintf(out,capacity,"%s",sqlite3_column_text(s,0));
        else if (rc==SQLITE_DONE) found=0;
    }
    sqlite3_finalize(s);
    return found;
}
