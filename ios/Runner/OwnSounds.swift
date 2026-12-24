import AVFoundation
import os

private let log = Logger(subsystem: "com.asanali.shuffleAlarm", category: "sounds")

/// Copies of the person's own sounds, which the app's database holds and Swift cannot read: the
/// whole file for the app to play, and for AlarmKit the part that rings, as a .caf in
/// `Library/Sounds` (docs/DECISIONS.md, 5.1). They never leave the phone.
enum OwnSounds {
  /// AlarmKit plays only sounds under 30 s.
  static let longest: TimeInterval = 29.8

  private static let files = FileManager.default
  private static let folder = files.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("own_sounds")
  private static let alarms = files.urls(for: .libraryDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("Sounds")
  private static let prefix = "own-"

  static func isOwn(_ path: String) -> Bool { path.hasPrefix("user:") }

  static func has(_ path: String) -> Bool {
    files.fileExists(atPath: original(path).path)
  }

  static func original(_ path: String) -> URL { folder.appendingPathComponent(name(path)) }

  /// The file of `sound` for AlarmKit, by its name in `Library/Sounds`.
  static func alarmFile(_ sound: RingSound) -> String {
    "\(prefix)\(name(sound.path))-\(Int((sound.from * 1000).rounded())).caf"
  }

  private static func name(_ path: String) -> String {
    path.dropFirst(isOwn(path) ? 5 : 0).replacingOccurrences(
      of: "[^A-Za-z0-9_-]", with: "_", options: .regularExpression)
  }

  /// How long the file `alarmFile` is, in seconds; null without one.
  static func length(of alarmFile: String) -> TimeInterval? {
    length(alarms.appendingPathComponent(alarmFile))
  }

  private static func length(_ file: URL) -> TimeInterval? {
    guard let audio = try? AVAudioFile(forReading: file), audio.length > 0 else { return nil }
    return Double(audio.length) / audio.fileFormat.sampleRate
  }

  /// Keeps `data` as the sound at `path`, and returns its length; null if it cannot be read.
  static func add(path: String, data: Data) -> TimeInterval? {
    let part = folder.appendingPathComponent("\(name(path)).part")
    defer { try? files.removeItem(at: part) }
    do {
      try files.createDirectory(at: folder, withIntermediateDirectories: true)
      try data.write(to: part)
      guard let length = length(part) else { return nil }
      try replace(original(path), with: part)
      return length
    } catch {
      log.error("Could not keep a sound: \(error)")
      return nil
    }
  }

  /// Cuts the part that rings out of each of the person's own sounds in `sounds`.
  static func prepare(_ sounds: [RingSound]) {
    for sound in sounds where isOwn(sound.path) {
      let file = alarms.appendingPathComponent(alarmFile(sound))
      guard !files.fileExists(atPath: file.path) else { continue }
      do {
        try files.createDirectory(at: alarms, withIntermediateDirectories: true)
        let part = alarms.appendingPathComponent("\(prefix)part.caf")
        try cut(original(sound.path), from: sound.from, to: part)
        // The alarm can ring before the first unlock after a restart.
        try files.setAttributes(
          [.protectionKey: FileProtectionType.none], ofItemAtPath: part.path)
        try replace(file, with: part)
      } catch {
        log.error("Could not cut a sound for the alarm: \(error)")
      }
    }
  }

  /// Deletes the copies of all sounds but `sounds`.
  static func keepOnly(_ sounds: [RingSound]) {
    let own = sounds.filter { isOwn($0.path) }
    delete(in: folder, except: Set(own.map { name($0.path) }))
    delete(in: alarms, except: Set(own.map(alarmFile)))
  }

  private static func delete(in folder: URL, except kept: Set<String>) {
    let names = (try? files.contentsOfDirectory(atPath: folder.path)) ?? []
    for file in names where !kept.contains(file) {
      if folder == alarms, !file.hasPrefix(prefix) { continue }
      try? files.removeItem(at: folder.appendingPathComponent(file))
    }
  }

  private static func replace(_ file: URL, with part: URL) throws {
    try? files.removeItem(at: file)
    try files.moveItem(at: part, to: file)
  }

  private static func cut(_ source: URL, from: TimeInterval, to target: URL) throws {
    let input = try AVAudioFile(forReading: source)
    let format = input.processingFormat
    let start = AVAudioFramePosition(from * format.sampleRate)
    // A part past the end of the file would be silence.
    input.framePosition = start < input.length ? start : 0
    var left = AVAudioFrameCount(
      min(Double(input.length - input.framePosition), longest * format.sampleRate))
    let output = try AVAudioFile(
      forWriting: target,
      settings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: format.sampleRate,
        AVNumberOfChannelsKey: format.channelCount, AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
      ], commonFormat: format.commonFormat, interleaved: format.isInterleaved)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 65536)!
    while left > 0 {
      try input.read(into: buffer, frameCount: min(left, buffer.frameCapacity))
      if buffer.frameLength == 0 { break }
      try output.write(from: buffer)
      left -= min(left, buffer.frameLength)
    }
  }
}
