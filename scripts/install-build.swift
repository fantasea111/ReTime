import Darwin
import Foundation

// Install the staged directory atomically. The caller cleans its private staging directory.
let source = CommandLine.arguments[1]
let destination = CommandLine.arguments[2]
let files = FileManager.default
var isDirectory: ObjCBool = false
if files.fileExists(atPath: destination, isDirectory: &isDirectory) {
    let isLink = try? files.destinationOfSymbolicLink(atPath: destination)
    let plist = URL(fileURLWithPath: destination).appendingPathComponent("Contents/Info.plist")
    guard isDirectory.boolValue, isLink == nil, let bytes = try? Data(contentsOf: plist),
          let info = (try? PropertyListSerialization.propertyList(from: bytes, format: nil)) as? [String: Any],
          info["CFBundleIdentifier"] as? String == "com.qishi.desktopreminders",
          let installedExecutable = info["CFBundleExecutable"] as? String,
          ["ReTime", "Shisu"].contains(installedExecutable) else {
        fputs("The destination belongs to a different item. Select an empty build directory.\n", stderr)
        exit(1)
    }
    if renamex_np(source, destination, UInt32(RENAME_SWAP)) != 0 { perror("Install bundle"); exit(1) }
} else if renamex_np(source, destination, UInt32(RENAME_EXCL)) != 0 {
    perror("Install bundle")
    exit(1)
}
