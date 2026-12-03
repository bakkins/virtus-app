import 'package:virtus_app/services/image_picker_service.dart';

class FakeImagePickerService implements ImagePickerService {
  FakeImagePickerService({this.picked});

  final PickedImage? picked;

  @override
  Future<PickedImage?> pickAvatar() async => picked;
}
