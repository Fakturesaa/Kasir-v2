const maxProductImportSizeBytes = 10 * 1024 * 1024;
const maxProductImportRows = 5000;

void validateProductImportLimits({
  required int fileSizeBytes,
  required int dataRows,
}) {
  if (fileSizeBytes > maxProductImportSizeBytes) {
    throw const FormatException('Ukuran file impor maksimal 10 MB.');
  }
  if (dataRows > maxProductImportRows) {
    throw const FormatException('Impor maksimal 5000 baris produk.');
  }
}
