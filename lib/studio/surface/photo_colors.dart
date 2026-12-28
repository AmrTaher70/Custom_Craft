import 'package:custom_craft/studio/model/effects.dart';

/// The colour matrix for the filter and the sliders of [effects], as
/// [ColorFilter.matrix] wants it. Null when they change nothing.
List<double>? photoColors(Effects effects) {
  final steps = [
    if (effects.brightness != 0) _plus(effects.brightness * 90),
    if (effects.contrast != 0) _contrast(1 + effects.contrast * 0.8),
    if (effects.saturation != 0) _saturation(1 + effects.saturation),
    if (_filters[effects.filter] case final filter?) filter,
  ];
  return steps.isEmpty ? null : steps.reduce((a, b) => _then(a, b));
}

/// [first], and then [second].
List<double> _then(List<double> first, List<double> second) => [
      for (var row = 0; row < 4; row++)
        for (var column = 0; column < 5; column++)
          [
            for (var k = 0; k < 4; k++)
              second[row * 5 + k] * first[k * 5 + column],
            if (column == 4) second[row * 5 + 4],
          ].reduce((a, b) => a + b),
    ];

List<double> _plus(double amount) => _channels(1, amount);

List<double> _contrast(double by) => _channels(by, 127.5 * (1 - by));

List<double> _channels(double by, double plus) => [
      by, 0, 0, 0, plus, //
      0, by, 0, 0, plus, //
      0, 0, by, 0, plus, //
      0, 0, 0, 1, 0, //
    ];

/// How much light the eye sees in red, green and blue.
const _light = [0.2126, 0.7152, 0.0722];

List<double> _saturation(double by) => [
      for (var row = 0; row < 3; row++) ...[
        for (var k = 0; k < 3; k++) _light[k] * (1 - by) + (k == row ? by : 0),
        0,
        0,
      ],
      0, 0, 0, 1, 0, //
    ];

final Map<PhotoFilter, List<double>> _filters = {
  PhotoFilter.mono: _saturation(0),
  PhotoFilter.sepia: [
    0.393, 0.769, 0.189, 0, 0, //
    0.349, 0.686, 0.168, 0, 0, //
    0.272, 0.534, 0.131, 0, 0, //
    0, 0, 0, 1, 0, //
  ],
  PhotoFilter.vivid: _then(_saturation(1.45), _contrast(1.12)),
  PhotoFilter.faded: _then(_saturation(0.7), _channels(0.78, 38)),
  PhotoFilter.warm: [
    1.1, 0, 0, 0, 10, //
    0, 1.02, 0, 0, 2, //
    0, 0, 0.84, 0, 0, //
    0, 0, 0, 1, 0, //
  ],
  PhotoFilter.cool: [
    0.86, 0, 0, 0, 0, //
    0, 1, 0, 0, 2, //
    0, 0, 1.12, 0, 10, //
    0, 0, 0, 1, 0, //
  ],
  PhotoFilter.invert: _channels(-1, 255),
};
