import 'package:flutter_test/flutter_test.dart';

import 'package:floraluxe/models/flora_models.dart';

void main() {
  test('custom bouquet options round-trip with the displayed price', () {
    const options = CustomBouquetOptions(
      flowers: {'Rose': 2, 'Tulip': 1, 'Lily': 0},
      wrapper: 'Cellophane',
      ribbon: 'Pink Ribbon',
      size: 'Medium',
      message: 'Happy birthday',
    );

    expect(options.displayPrice, 245);
    expect(
      CustomBouquetOptions.fromMap(options.toMap()).toMap(),
      options.toMap(),
    );
    expect(options.description, contains('Rose x 2, Tulip x 1'));
  });

  test('saved custom bouquet rejects invalid flower quantities', () {
    expect(
      () => CustomBouquetOptions.fromMap({
        'flowers': {'Rose': -1},
        'wrapper': 'Kraft',
        'ribbon': 'Pink Ribbon',
        'size': 'Small',
        'message': '',
      }),
      throwsFormatException,
    );
  });
}
