import CoreAudio
import Foundation

private let systemObject = AudioObjectID(kAudioObjectSystemObject)
private let enforcementQueue = DispatchQueue(label: "io.github.daniel-p-green.audio-input-guard")

private struct Options {
    var deviceName: String?
    var listDevices = false
    var runOnce = false
    var showStatus = false
    var showHelp = false
}

private func usage() {
    print("""
    Usage: audio-input-guard --device <name> [--once | --status]
           audio-input-guard --list

    Options:
      --device <name>  Preferred input device name (exact match)
      --list           List connected audio input devices
      --once           Set the preferred device once, then exit
      --status         Show preferred-device availability and the current default
      --help           Show this help
    """)
}

private func parseOptions() -> Options? {
    var options = Options()
    var index = 1

    while index < CommandLine.arguments.count {
        switch CommandLine.arguments[index] {
        case "--device":
            guard index + 1 < CommandLine.arguments.count else { return nil }
            options.deviceName = CommandLine.arguments[index + 1]
            index += 2
        case "--list":
            options.listDevices = true
            index += 1
        case "--once":
            options.runOnce = true
            index += 1
        case "--status":
            options.showStatus = true
            index += 1
        case "--help", "-h":
            options.showHelp = true
            index += 1
        default:
            return nil
        }
    }

    return options
}

private func log(_ message: String) {
    let timestamp = ISO8601DateFormatter().string(from: Date())
    print("[\(timestamp)] \(message)")
    fflush(stdout)
}

private func allAudioDevices() -> [AudioObjectID] {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDevices,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(systemObject, &address, 0, nil, &size) == noErr else {
        return []
    }

    let count = Int(size) / MemoryLayout<AudioObjectID>.size
    var devices = [AudioObjectID](repeating: 0, count: count)
    guard AudioObjectGetPropertyData(systemObject, &address, 0, nil, &size, &devices) == noErr else {
        return []
    }
    return devices
}

private func deviceName(_ deviceID: AudioObjectID) -> String? {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertyName,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    var name: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &name) == noErr,
          let name else {
        return nil
    }
    return name.takeRetainedValue() as String
}

private func hasInputStreams(_ deviceID: AudioObjectID) -> Bool {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyStreams,
        mScope: kAudioDevicePropertyScopeInput,
        mElement: kAudioObjectPropertyElementMain
    )
    var size: UInt32 = 0
    return AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size) == noErr
        && size >= UInt32(MemoryLayout<AudioStreamID>.size)
}

private func inputDevices() -> [(id: AudioObjectID, name: String)] {
    allAudioDevices()
        .filter(hasInputStreams)
        .compactMap { id in deviceName(id).map { (id: id, name: $0) } }
}

private func defaultInputDevice() -> AudioObjectID? {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    var deviceID = AudioObjectID(0)
    var size = UInt32(MemoryLayout<AudioObjectID>.size)
    guard AudioObjectGetPropertyData(systemObject, &address, 0, nil, &size, &deviceID) == noErr else {
        return nil
    }
    return deviceID
}

private func setDefaultInputDevice(_ deviceID: AudioObjectID) -> OSStatus {
    var address = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultInputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    var newDefault = deviceID
    let size = UInt32(MemoryLayout<AudioObjectID>.size)
    return AudioObjectSetPropertyData(systemObject, &address, 0, nil, size, &newDefault)
}

@discardableResult
private func enforcePreferredInput(_ preferredName: String) -> Bool {
    guard let preferredDevice = inputDevices().first(where: { $0.name == preferredName }) else {
        return false
    }
    guard defaultInputDevice() != preferredDevice.id else {
        return true
    }

    let status = setDefaultInputDevice(preferredDevice.id)
    if status == noErr {
        log("Restored default input to \(preferredName)")
        return true
    }

    log("Could not restore \(preferredName); Core Audio status \(status)")
    return false
}

private var preferredInputName = ""

private func scheduleEnforcement() {
    enforcementQueue.async {
        enforcePreferredInput(preferredInputName)
        enforcementQueue.asyncAfter(deadline: .now() + 0.5) {
            enforcePreferredInput(preferredInputName)
        }
    }
}

private let propertyListener: AudioObjectPropertyListenerProc = { _, _, _, _ in
    scheduleEnforcement()
    return noErr
}

guard let options = parseOptions() else {
    usage()
    exit(64)
}

if options.showHelp {
    usage()
    exit(0)
}

if options.listDevices {
    for name in Set(inputDevices().map(\.name)).sorted() {
        print(name)
    }
    exit(0)
}

guard let configuredName = options.deviceName, !configuredName.isEmpty else {
    usage()
    exit(64)
}
preferredInputName = configuredName

if options.showStatus {
    let available = inputDevices().contains(where: { $0.name == preferredInputName })
    let currentName = defaultInputDevice().flatMap(deviceName) ?? "Unknown"
    print("Preferred input: \(preferredInputName)")
    print("Preferred input connected: \(available ? "yes" : "no")")
    print("Current default input: \(currentName)")
    exit(available && currentName == preferredInputName ? 0 : 1)
}

if options.runOnce {
    exit(enforcePreferredInput(preferredInputName) ? 0 : 1)
}

var devicesAddress = AudioObjectPropertyAddress(
    mSelector: kAudioHardwarePropertyDevices,
    mScope: kAudioObjectPropertyScopeGlobal,
    mElement: kAudioObjectPropertyElementMain
)
var defaultInputAddress = AudioObjectPropertyAddress(
    mSelector: kAudioHardwarePropertyDefaultInputDevice,
    mScope: kAudioObjectPropertyScopeGlobal,
    mElement: kAudioObjectPropertyElementMain
)

let devicesStatus = AudioObjectAddPropertyListener(
    systemObject,
    &devicesAddress,
    propertyListener,
    nil
)
let defaultStatus = AudioObjectAddPropertyListener(
    systemObject,
    &defaultInputAddress,
    propertyListener,
    nil
)

guard devicesStatus == noErr, defaultStatus == noErr else {
    log("Could not start Core Audio listeners (devices: \(devicesStatus), default: \(defaultStatus))")
    exit(1)
}

log("Watching for \(preferredInputName)")
scheduleEnforcement()
dispatchMain()
