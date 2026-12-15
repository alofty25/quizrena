/// English to Arabic translation, abstract so tests can use a fake.
abstract class TranslatorService {
  /// Whether the Arabic model is already on the device.
  Future<bool> isModelReady();

  /// Downloads the Arabic model, throws if it fails.
  Future<void> downloadModel();

  Future<String> translate(String text);

  Future<void> dispose();
}
