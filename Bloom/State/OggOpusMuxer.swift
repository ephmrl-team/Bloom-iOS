//
//  OggOpusMuxer.swift
//  Bloom
//

import AudioToolbox
import Foundation

enum OggOpusMuxerError: Error {
    case cannotOpen
    case readFailed
    case emptyStream
}

private struct OpusPacketStream {
    let packets: [[UInt8]]
    let preSkip: UInt16
    let validFrames: Int64
    let framesPerPacket: Int
}

private struct OpusPacketTable {
    let validFrames: Int64
    let priming: Int32
    let remainder: Int32
}

private struct OggPageHeader {
    let flags: UInt8
    let granule: Int64
    let serial: UInt32
    let sequence: UInt32
}

/// Wraps the Opus packets of a CAF file into a standard Ogg Opus stream.
nonisolated enum OggOpusMuxer {
    private static let serial: UInt32 = 0x426C_6F6D

    static func mux(cafURL: URL, oggURL: URL) throws {
        let stream = try readPackets(from: cafURL)
        guard !stream.packets.isEmpty else { throw OggOpusMuxerError.emptyStream }
        var output: [UInt8] = []
        var sequence: UInt32 = 0
        appendHeaderPages(stream, sequence: &sequence, output: &output)
        appendAudio(stream, sequence: &sequence, output: &output)
        try Data(output).write(to: oggURL, options: .atomic)
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: oggURL.path
        )
    }

    private static func appendHeaderPages(
        _ stream: OpusPacketStream,
        sequence: inout UInt32,
        output: inout [UInt8]
    ) {
        let head = OggPageHeader(flags: 0x02, granule: 0, serial: serial, sequence: sequence)
        output.append(contentsOf: makePage(head, packets: [buildHead(preSkip: stream.preSkip)]))
        sequence += 1
        let tags = OggPageHeader(flags: 0x00, granule: 0, serial: serial, sequence: sequence)
        output.append(contentsOf: makePage(tags, packets: [buildTags()]))
        sequence += 1
    }

    private static func appendAudio(
        _ stream: OpusPacketStream,
        sequence: inout UInt32,
        output: inout [UInt8]
    ) {
        let finalGranule = Int64(stream.preSkip) + stream.validFrames
        var cumulative: Int64 = 0
        var index = 0
        while index < stream.packets.count {
            let end = min(stream.packets.count, index + 10)
            let isLast = end == stream.packets.count
            let group = Array(stream.packets[index ..< end])
            cumulative += Int64(group.count * stream.framesPerPacket)
            let header = OggPageHeader(
                flags: isLast ? 0x04 : 0x00,
                granule: isLast ? finalGranule : min(cumulative, finalGranule),
                serial: serial,
                sequence: sequence
            )
            output.append(contentsOf: makePage(header, packets: group))
            sequence += 1
            index = end
        }
    }

    private static func readPackets(from cafURL: URL) throws -> OpusPacketStream {
        var fileID: AudioFileID?
        let status = AudioFileOpenURL(cafURL as CFURL, .readPermission, 0, &fileID)
        guard status == noErr, let fileID else { throw OggOpusMuxerError.cannotOpen }
        defer { AudioFileClose(fileID) }

        let format = try audioFormat(of: fileID)
        let table = try packetTable(of: fileID)
        let count = try packetCount(of: fileID)
        let maxPacket = try maxPacketSize(of: fileID)
        let packets = try readPackets(fileID: fileID, count: Int(count), maxPacketSize: Int(maxPacket))
        let framesPerPacket = Int(format.mFramesPerPacket) > 0 ? Int(format.mFramesPerPacket) : 960
        let valid = table.validFrames > 0
            ? table.validFrames
            : Int64(packets.count * framesPerPacket) - Int64(table.priming) - Int64(table.remainder)
        return OpusPacketStream(
            packets: packets,
            preSkip: UInt16(clamping: table.priming),
            validFrames: max(0, valid),
            framesPerPacket: framesPerPacket
        )
    }

    private static func audioFormat(of fileID: AudioFileID) throws -> AudioStreamBasicDescription {
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        guard AudioFileGetProperty(fileID, kAudioFilePropertyDataFormat, &size, &format) == noErr else {
            throw OggOpusMuxerError.readFailed
        }
        return format
    }

    private static func packetTable(of fileID: AudioFileID) throws -> OpusPacketTable {
        var info = AudioFilePacketTableInfo()
        var size = UInt32(MemoryLayout<AudioFilePacketTableInfo>.size)
        guard AudioFileGetProperty(fileID, kAudioFilePropertyPacketTableInfo, &size, &info) == noErr else {
            throw OggOpusMuxerError.readFailed
        }
        return OpusPacketTable(
            validFrames: info.mNumberValidFrames,
            priming: info.mPrimingFrames,
            remainder: info.mRemainderFrames
        )
    }

    private static func packetCount(of fileID: AudioFileID) throws -> UInt64 {
        var count: UInt64 = 0
        var size = UInt32(MemoryLayout<UInt64>.size)
        guard AudioFileGetProperty(fileID, kAudioFilePropertyAudioDataPacketCount, &size, &count) == noErr else {
            throw OggOpusMuxerError.readFailed
        }
        return count
    }

    private static func maxPacketSize(of fileID: AudioFileID) throws -> UInt32 {
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioFileGetProperty(fileID, kAudioFilePropertyPacketSizeUpperBound, &size, &value) == noErr else {
            throw OggOpusMuxerError.readFailed
        }
        return value
    }

    private static func readPackets(
        fileID: AudioFileID,
        count: Int,
        maxPacketSize: Int
    ) throws -> [[UInt8]] {
        guard count > 0, maxPacketSize > 0 else { return [] }
        var data = [UInt8](repeating: 0, count: count * maxPacketSize)
        var descriptions = [AudioStreamPacketDescription](repeating: .init(), count: count)
        var ioBytes = UInt32(data.count)
        var ioPackets = UInt32(count)
        let status = AudioFileReadPacketData(fileID, false, &ioBytes, &descriptions, 0, &ioPackets, &data)
        guard status == noErr else { throw OggOpusMuxerError.readFailed }
        return (0 ..< Int(ioPackets)).map { index in
            let description = descriptions[index]
            let start = Int(description.mStartOffset)
            let length = Int(description.mDataByteSize)
            return Array(data[start ..< (start + length)])
        }
    }

    private static func buildHead(preSkip: UInt16) -> [UInt8] {
        var head = Array("OpusHead".utf8)
        head.append(1)
        head.append(1)
        head.append(UInt8(preSkip & 0xFF))
        head.append(UInt8(preSkip >> 8))
        appendLittleEndian(UInt64(48000), to: &head, byteCount: 4)
        head.append(contentsOf: [0, 0, 0])
        return head
    }

    private static func buildTags() -> [UInt8] {
        let vendor = Array("Bloom".utf8)
        var tags = Array("OpusTags".utf8)
        appendLittleEndian(UInt64(vendor.count), to: &tags, byteCount: 4)
        tags.append(contentsOf: vendor)
        tags.append(contentsOf: [0, 0, 0, 0])
        return tags
    }

    private static func makePage(_ header: OggPageHeader, packets: [[UInt8]]) -> [UInt8] {
        var segments: [UInt8] = []
        var payload: [UInt8] = []
        for packet in packets {
            appendLacing(for: packet.count, to: &segments)
            payload.append(contentsOf: packet)
        }
        var bytes = Array("OggS".utf8)
        bytes.append(0)
        bytes.append(header.flags)
        appendLittleEndian(UInt64(bitPattern: header.granule), to: &bytes, byteCount: 8)
        appendLittleEndian(UInt64(header.serial), to: &bytes, byteCount: 4)
        appendLittleEndian(UInt64(header.sequence), to: &bytes, byteCount: 4)
        bytes.append(contentsOf: [0, 0, 0, 0])
        bytes.append(UInt8(segments.count))
        bytes.append(contentsOf: segments)
        bytes.append(contentsOf: payload)
        let checksum = oggCRC(bytes)
        for index in 0 ..< 4 {
            bytes[22 + index] = UInt8((checksum >> UInt32(8 * index)) & 0xFF)
        }
        return bytes
    }

    private static func appendLacing(for length: Int, to segments: inout [UInt8]) {
        var remaining = length
        while remaining >= 255 {
            segments.append(255)
            remaining -= 255
        }
        segments.append(UInt8(remaining))
    }

    private static func appendLittleEndian(_ value: UInt64, to bytes: inout [UInt8], byteCount: Int) {
        for index in 0 ..< byteCount {
            bytes.append(UInt8((value >> UInt64(8 * index)) & 0xFF))
        }
    }

    private static func oggCRC(_ bytes: [UInt8]) -> UInt32 {
        var crc: UInt32 = 0
        for byte in bytes {
            crc ^= UInt32(byte) << 24
            for _ in 0 ..< 8 {
                crc = crc & 0x8000_0000 != 0 ? (crc << 1) ^ 0x04C1_1DB7 : crc << 1
            }
        }
        return crc
    }
}
