import 'dart:math' as math;

double normalizeHeading(double degrees) => (degrees % 360 + 360) % 360;

/// Signed clockwise turn along the shorter arc.
double qiblaTurn(double bearing, double heading) =>
    (bearing - heading + 540) % 360 - 180;

class QiblaReading {
  const QiblaReading({
    required this.heading,
    required this.tilt,
    required this.accuracy,
    required this.timestamp,
    this.headingError,
  });

  final double heading;
  final double tilt;
  final int accuracy;
  final int timestamp;
  final double? headingError;

  static QiblaReading? fromPlatform(Object? value) {
    if (value is! Map) return null;
    final heading = value['heading'];
    final tilt = value['tilt'];
    final accuracy = value['accuracy'];
    final timestamp = value['timestamp'];
    final error = value['headingError'];
    if (heading is! num ||
        !heading.isFinite ||
        tilt is! num ||
        !tilt.isFinite ||
        tilt < 0 ||
        tilt > 180 ||
        accuracy is! int ||
        accuracy < -1 ||
        accuracy > 3 ||
        timestamp is! int ||
        timestamp < 0) {
      return null;
    }
    return QiblaReading(
      heading: normalizeHeading(heading.toDouble()),
      tilt: tilt.toDouble(),
      accuracy: accuracy,
      timestamp: timestamp,
      headingError: error is num && error.isFinite && error >= 0
          ? error.toDouble()
          : null,
    );
  }
}

class QiblaHeadingFilter {
  double? _heading;
  int? _timestamp;

  double update(double heading, int timestamp) {
    final previous = _heading;
    final elapsed = _timestamp == null ? 0 : timestamp - _timestamp!;
    _timestamp = timestamp;
    if (previous == null || elapsed <= 0 || elapsed > 500000) {
      return _heading = normalizeHeading(heading);
    }
    final delta = qiblaTurn(heading, previous);
    final weight = delta.abs() > 8 ? .85 : 1 - math.exp(-elapsed / 45000);
    return _heading = normalizeHeading(previous + delta * weight);
  }

  void reset() {
    _heading = null;
    _timestamp = null;
  }
}
