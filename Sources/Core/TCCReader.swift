import Foundation
import SQLite3

enum TCCReaderError: Error {
    case cannotOpen(String)
    case queryFailed(String)
}

struct TCCReadResult {
    var rows: [TCCRow] = []
    var unreadable: [TCCSource] = []
    var userListHidden = false   // macOS 27 and later: Camera and Microphone cannot be read
}

struct TCCReader {
    static let userDBPath = NSHomeDirectory() + "/Library/Application Support/com.apple.TCC/TCC.db"
    static let systemDBPath = "/Library/Application Support/com.apple.TCC/TCC.db"

    // Returns merged rows: user DB rows take precedence over system DB rows.
    // A database that cannot be read is listed in `unreadable`, never silently skipped,
    // so the UI cannot mistake a failed read for "no problems".
    static func readAll(userPath: String = userDBPath, systemPath: String = systemDBPath) -> TCCReadResult {
        var seen = Set<String>()  // key = "service:client"
        var result = TCCReadResult()

        for (path, source) in [(userPath, TCCSource.user), (systemPath, .system)] {
            do {
                for row in try read(path: path, source: source)
                where seen.insert("\(row.service):\(row.client)").inserted {
                    result.rows.append(row)
                }
            } catch {
                result.unreadable.append(source)
            }
        }

        // macOS 27 moved the user list to a place no app may read. The system list is protected
        // by Full Disk Access, so if that one opened and the user file does not exist, it has moved.
        if result.unreadable == [.user], !FileManager.default.fileExists(atPath: userPath) {
            result.unreadable = []
            result.userListHidden = true
        }
        return result
    }

    static func canRead(path: String) -> Bool {
        (try? read(path: path, source: .user)) != nil
    }

    // Reads one TCC.db. Throws if the file cannot be opened or the query fails.
    static func read(path: String, source: TCCSource) throws -> [TCCRow] {
        var db: OpaquePointer?
        let openResult = sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil)
        defer { sqlite3_close(db) }  // SQLite needs this even when opening fails
        guard openResult == SQLITE_OK, let db = db else {
            throw TCCReaderError.cannotOpen(path)
        }

        let sql = "SELECT service, client, client_type, auth_value, csreq FROM access"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
            throw TCCReaderError.queryFailed(path)
        }
        defer { sqlite3_finalize(stmt) }

        var rows: [TCCRow] = []
        var step = sqlite3_step(stmt)
        while step == SQLITE_ROW {
            let service   = columnText(stmt, 0)
            let client    = columnText(stmt, 1)
            let clientType = Int(sqlite3_column_int(stmt, 2))
            let authValue  = Int(sqlite3_column_int(stmt, 3))
            let csreq      = columnBlob(stmt, 4)

            rows.append(TCCRow(
                service: service,
                client: client,
                clientType: clientType,
                authValue: authValue,
                csreq: csreq,
                source: source
            ))
            step = sqlite3_step(stmt)
        }
        // Anything but DONE means reading stopped early, so the list is incomplete.
        guard step == SQLITE_DONE else { throw TCCReaderError.queryFailed(path) }
        return rows
    }

    private static func columnText(_ stmt: OpaquePointer, _ col: Int32) -> String {
        if let ptr = sqlite3_column_text(stmt, col) {
            return String(cString: ptr)
        }
        return ""
    }

    private static func columnBlob(_ stmt: OpaquePointer, _ col: Int32) -> Data? {
        let count = sqlite3_column_bytes(stmt, col)
        guard count > 0 else { return nil }
        guard let ptr = sqlite3_column_blob(stmt, col) else { return nil }
        return Data(bytes: ptr, count: Int(count))
    }
}
