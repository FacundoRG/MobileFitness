import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:mobile_fitness/features/profile_photo/profile_photo_models.dart';

void main() {
  Uint8List createImage({
    int width = 600,
    int height = 400,
  }) {
    final image = img.Image(
      width: width,
      height: height,
      numChannels: 3,
    );

    img.fill(
      image,
      color: img.ColorRgb8(
        120,
        95,
        190,
      ),
    );

    return img.encodeJpg(
      image,
      quality: 95,
    );
  }

  // PRUEBA 01

  test('Recortar una imagen horizontal al centro', () {
    final crop = profileCropRect(
      width: 600,
      height: 400,
      crop: ProfilePhotoCrop.center,
    );

    expect(crop.x, 100);
    expect(crop.y, 0);
    expect(crop.size, 400);
  });

  // PRUEBA 02

  test('Recortar una imagen vertical al centro', () {
    final crop = profileCropRect(
      width: 400,
      height: 600,
      crop: ProfilePhotoCrop.center,
    );

    expect(crop.x, 0);
    expect(crop.y, 100);
    expect(crop.size, 400);
  });

  // PRUEBA 03

  test('Recortar desde el inicio', () {
    final crop = profileCropRect(
      width: 600,
      height: 400,
      crop: ProfilePhotoCrop.start,
    );

    expect(crop.x, 0);
    expect(crop.y, 0);
    expect(crop.size, 400);
  });

  // PRUEBA 04

  test('Recortar desde el final', () {
    final crop = profileCropRect(
      width: 600,
      height: 400,
      crop: ProfilePhotoCrop.end,
    );

    expect(crop.x, 200);
    expect(crop.y, 0);
    expect(crop.size, 400);
  });

  // PRUEBA 05

  test('Rechazar dimensiones incorrectas', () {
    expect(
          () => profileCropRect(
        width: 0,
        height: 400,
        crop: ProfilePhotoCrop.center,
      ),
      throwsArgumentError,
    );
  });

  // PRUEBA 06

  test('Preparar las tres opciones de recorte', () {
    final original = createImage();

    final photos = prepareProfilePhotos(
      original,
    );

    expect(photos.length, 3);

    expect(
      photos.every(isValidProfilePhoto),
      isTrue,
    );
  });

  // PRUEBA 07

  test('La imagen final mide 320 por 320 píxeles', () {
    final photos = prepareProfilePhotos(
      createImage(),
    );

    final decoded = img.decodeJpg(
      photos[ProfilePhotoCrop.center.index],
    );

    expect(decoded, isNotNull);

    expect(
      decoded!.width,
      profilePhotoSize,
    );

    expect(
      decoded.height,
      profilePhotoSize,
    );
  });

  // PRUEBA 08

  test('La fotografía respeta el límite de almacenamiento', () {
    final photos = prepareProfilePhotos(
      createImage(),
    );

    for (final photo in photos) {
      expect(
        photo.length,
        lessThanOrEqualTo(
          profilePhotoMaxOutputBytes,
        ),
      );
    }
  });

  // PRUEBA 09

  test('Rechazar archivos vacíos o inválidos', () {
    expect(
          () => prepareProfilePhotos(
        Uint8List(0),
      ),
      throwsFormatException,
    );

    expect(
          () => prepareProfilePhotos(
        Uint8List.fromList([1, 2, 3, 4]),
      ),
      throwsFormatException,
    );

    expect(
      isValidProfilePhoto(
        Uint8List(0),
      ),
      isFalse,
    );
  });

  // PRUEBA 10

  test('Rechazar imágenes finales de dimensiones incorrectas', () {
    final invalid = createImage(
      width: 100,
      height: 100,
    );

    expect(
      isValidProfilePhoto(invalid),
      isFalse,
    );
  });
}