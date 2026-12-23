import 'package:flutter_test/flutter_test.dart';
import 'package:luminacam/features/filters/filter_models.dart';
import 'package:luminacam/features/filters/lut_generator.dart';

void main() {
  test('Procedural 33x33x33 3D LUT generator produces valid .cube data', () {
    final clarendon = FilterCatalog.lutById('clarendon');
    final lattice = LutGenerator.generateLutLattice(clarendon.recipe);
    expect(lattice.length, 33 * 33 * 33 * 3);

    final cube = LutGenerator.buildCubeFileContent(clarendon.name, clarendon.recipe);
    expect(cube, contains('LUT_3D_SIZE 33'));
    expect(cube, contains('TITLE "Clarendon"'));
  });

  test('Catalog contains 7 Photographic Styles, 10 Free + 12 Pro LUTs', () {
    expect(FilterCatalog.photographicStyles.length, 7);
    final freeLuts = FilterCatalog.lutPresets
        .where((l) => !l.isPro && l.id != 'none')
        .length;
    final proLuts = FilterCatalog.lutPresets.where((l) => l.isPro).length;
    expect(freeLuts, 10);
    expect(proLuts, 12);
  });
}
