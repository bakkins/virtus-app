import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

class PickedImage {
  const PickedImage({required this.bytes, required this.extension});

  final Uint8List bytes;
  final String extension;
}

abstract class ImagePickerService {
  Future<PickedImage?> pickAvatar();
}

class NoopImagePickerService implements ImagePickerService {
  const NoopImagePickerService();

  @override
  Future<PickedImage?> pickAvatar() async => null;
}

class DeviceImagePickerService implements ImagePickerService {
  DeviceImagePickerService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedImage?> pickAvatar() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 512,
      maxHeight: 512,
    );
    if (image == null) return null;

    final bytes = await image.readAsBytes();
    final extension = image.name.split('.').last.toLowerCase();
    final safeExtension = switch (extension) {
      'jpg' || 'jpeg' || 'png' || 'webp' => extension,
      _ => 'jpg',
    };

    return PickedImage(bytes: bytes, extension: safeExtension);
  }
}
