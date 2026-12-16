import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Gets a receipt image from the camera or the gallery (screenshots live there).
abstract class ReceiptPicker {
  /// Returns a file path, or null if the user backed out.
  Future<String?> pick({required bool camera});
}

class ImagePickerReceiptPicker implements ReceiptPicker {
  const ImagePickerReceiptPicker();

  @override
  Future<String?> pick({required bool camera}) async {
    final file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 2000,
    );
    return file?.path;
  }
}

/// Turns an image into text. On-device, free, works offline.
abstract class ReceiptReader {
  Future<String> readText(String imagePath);
}

class MlKitReceiptReader implements ReceiptReader {
  const MlKitReceiptReader();

  @override
  Future<String> readText(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      return result.text;
    } finally {
      await recognizer.close();
    }
  }
}

/// Keeps receipt images in the app's own storage, as proof for taxes.
/// Stored paths are relative to the documents folder so they survive restores.
abstract class ReceiptStorage {
  /// Copies [sourcePath] into app storage and returns the relative path.
  Future<String> save(String sourcePath);

  Future<File> resolve(String relativePath);
}

class AppReceiptStorage implements ReceiptStorage {
  const AppReceiptStorage();

  Future<Directory> _root() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'receipts'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  @override
  Future<String> save(String sourcePath) async {
    final dir = await _root();
    final ext = p.extension(sourcePath).isEmpty
        ? '.jpg'
        : p.extension(sourcePath);
    final name = '${const Uuid().v4()}$ext';
    await File(sourcePath).copy(p.join(dir.path, name));
    return p.join('receipts', name);
  }

  @override
  Future<File> resolve(String relativePath) async {
    final docs = await getApplicationDocumentsDirectory();
    return File(p.join(docs.path, relativePath));
  }
}

final receiptPickerProvider = Provider<ReceiptPicker>(
  (ref) => const ImagePickerReceiptPicker(),
);
final receiptReaderProvider = Provider<ReceiptReader>(
  (ref) => const MlKitReceiptReader(),
);
final receiptStorageProvider = Provider<ReceiptStorage>(
  (ref) => const AppReceiptStorage(),
);
