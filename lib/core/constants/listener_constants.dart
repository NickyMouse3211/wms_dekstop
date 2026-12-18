abstract final class ListenerConstants {
  static const labelCompanyName = 'PT. AUTOCOMP SYSTEMS INDONESIA';

  static const appVersionLabel = 'v1.3.1';
  static const generateQrEnabled = bool.fromEnvironment(
    'GENERATE_QR_ENABLED',
    defaultValue: true,
  );
  static const defaultPort = 8765;
  static const maxRequestBytes = 4096;
  static const allowedExtensions = {
    '.pdf',
    '.png',
    '.jpg',
    '.jpeg',
    '.txt',
    '.docx',
    '.xlsx',
  };
}
