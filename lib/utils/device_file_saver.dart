import 'package:flutter/services.dart';

class SavedDeviceFile {
  final String uri;
  final String displayPath;

  const SavedDeviceFile({
    required this.uri,
    required this.displayPath,
  });
}

class DeviceFileSaver {
  static const MethodChannel _channel =
      MethodChannel('com.example.flutter_mobile_1/app_channel');

  static const String mimePdf = 'application/pdf';
  static const String mimeXlsx =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  /// Save raw file bytes into the device's public Downloads folder (Android MediaStore / Downloads).
  static Future<SavedDeviceFile> saveToDownloads({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    final res = await _channel.invokeMapMethod<String, dynamic>(
      'saveDownloadFile',
      {
        'bytes': bytes,
        'filename': filename,
        'mimeType': mimeType,
      },
    );
    if (res == null || res['uri'] == null) {
      throw Exception('Gagal menyimpan berkas ke folder Download.');
    }
    return SavedDeviceFile(
      uri: res['uri'].toString(),
      displayPath: res['displayPath']?.toString() ?? 'Download/$filename',
    );
  }

  /// Open a saved content URI with the installed document viewer (falls back to Share sheet).
  static Future<void> openUri({
    required String uri,
    required String mimeType,
  }) async {
    await _channel.invokeMethod('openSavedFile', {
      'uri': uri,
      'mimeType': mimeType,
    });
  }

  /// Open Android system share chooser for the saved content URI.
  static Future<void> shareUri({
    required String uri,
    required String mimeType,
    String title = 'Bagikan Laporan SPP',
  }) async {
    await _channel.invokeMethod('shareSavedFile', {
      'uri': uri,
      'mimeType': mimeType,
      'title': title,
    });
  }

  /// Launch Android system print / Save-as-PDF preview dialog using generated PDF bytes.
  static Future<void> printPdfBytes({
    required Uint8List bytes,
    required String jobName,
  }) async {
    await _channel.invokeMethod('printPdfBytes', {
      'bytes': bytes,
      'jobName': jobName,
    });
  }
}
