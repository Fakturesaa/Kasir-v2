import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_pos/core/utils/product_import_limits.dart';

void main() {
  test('accepts files and row counts at the configured limits', () {
    expect(
      () => validateProductImportLimits(
        fileSizeBytes: maxProductImportSizeBytes,
        dataRows: maxProductImportRows,
      ),
      returnsNormally,
    );
  });

  test('rejects import files larger than the configured size limit', () {
    expect(
      () => validateProductImportLimits(
        fileSizeBytes: maxProductImportSizeBytes + 1,
        dataRows: 1,
      ),
      throwsFormatException,
    );
  });

  test('rejects imports with too many product rows', () {
    expect(
      () => validateProductImportLimits(
        fileSizeBytes: 1,
        dataRows: maxProductImportRows + 1,
      ),
      throwsFormatException,
    );
  });
}
