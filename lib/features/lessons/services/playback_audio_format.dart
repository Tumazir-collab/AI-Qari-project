import 'dart:typed_data';

String playbackAudioMimeType(Uint8List bytes) =>
    bytes.length >= 4 &&
        bytes[0] == 0x66 &&
        bytes[1] == 0x4c &&
        bytes[2] == 0x61 &&
        bytes[3] == 0x43
    ? 'audio/flac'
    : 'audio/wav';
