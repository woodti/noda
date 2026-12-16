import Darwin
import Foundation
import NodaCore

let args = Array(CommandLine.arguments.dropFirst())

// Read stdin only when it is piped/redirected (not an interactive TTY),
// so interactive commands like `noda list` or `noda create "Demo"` never block.
let stdinText: String?
if isatty(STDIN_FILENO) == 0 {
    let data = FileHandle.standardInput.readDataToEndOfFile()
    stdinText = data.isEmpty ? nil : String(data: data, encoding: .utf8)
} else {
    stdinText = nil
}

let result = NodaCLIEngine.run(arguments: args, stdin: stdinText)
if !result.stdout.isEmpty {
    FileHandle.standardOutput.write(Data(result.stdout.utf8))
}
if !result.stderr.isEmpty {
    FileHandle.standardError.write(Data(result.stderr.utf8))
}
exit(result.exitCode)
