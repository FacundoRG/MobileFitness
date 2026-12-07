import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

// ==================================================
// MOBILEFITNESS PROFILE
// PROCESAMIENTO DE FOTOGRAFIAS
// ==================================================

const profilePhotoSize = 320;

const profilePhotoMaxInputBytes = 8 * 1024 * 1024;

const profilePhotoMaxOutputBytes = 48 * 1024;

const profilePhotoMaxPixels = 4000000;

// ==================================================
// POSICIONES DE RECORTE
// ==================================================

enum ProfilePhotoCrop {
  start,
  center,
  end,
}

extension ProfilePhotoCropInfo on ProfilePhotoCrop {
  String get label => switch (this) {
    ProfilePhotoCrop.start => 'Inicio',
    ProfilePhotoCrop.center => 'Centro',
    ProfilePhotoCrop.end => 'Final',
  };

  double get alignment => switch (this) {
    ProfilePhotoCrop.start => 0.0,
    ProfilePhotoCrop.center => 0.5,
    ProfilePhotoCrop.end => 1.0,
  };
}

// ==================================================
// DIMENSIONES DEL RECORTE
// ==================================================

class ProfileCropRect {
  final int x;
  final int y;
  final int size;

  const ProfileCropRect({
    required this.x,
    required this.y,
    required this.size,
  });
}

ProfileCropRect profileCropRect({
  required int width,
  required int height,
  required ProfilePhotoCrop crop,
}) {
  if (width <= 0 || height <= 0) {
    throw ArgumentError(
      'Dimensiones incorrectas.',
    );
  }

  final side = math.min(width, height);

  return ProfileCropRect(
    x: ((width - side) * crop.alignment)
        .round(),

    y: ((height - side) * crop.alignment)
        .round(),

    size: side,
  );
}

// ==================================================
// VALIDAR IMAGEN FINAL
// ==================================================

bool isValidProfilePhoto(Uint8List bytes) {
  if (bytes.length < 4 ||
      bytes.length > profilePhotoMaxOutputBytes) {
    return false;
  }

  // Comprobar encabezado JPEG.

  if (bytes[0] != 0xFF ||
      bytes[1] != 0xD8) {
    return false;
  }

  try {
    final decoder = img.JpegDecoder();

    final info = decoder.startDecode(bytes);

    return info != null &&
        info.width == profilePhotoSize &&
        info.height == profilePhotoSize &&
        decoder.decodeFrame(0) != null;
  } catch (_) {
    return false;
  }
}

// ==================================================
// GENERAR LAS TRES OPCIONES DE RECORTE
// ==================================================

List<Uint8List> prepareProfilePhotos(
    Uint8List bytes,
    ) {
  if (bytes.isEmpty ||
      bytes.length > profilePhotoMaxInputBytes) {
    throw const FormatException(
      'La fotografía supera el tamaño permitido.',
    );
  }

  final decoder = img.findDecoderForData(
    bytes,
  );

  if (decoder == null) {
    throw const FormatException(
      'Formato de fotografía no compatible.',
    );
  }

  final info = decoder.startDecode(bytes);

  if (info == null ||
      info.width <= 0 ||
      info.height <= 0 ||
      info.width * info.height >
          profilePhotoMaxPixels ||
      info.numFrames != 1) {
    throw const FormatException(
      'Utiliza una fotografía estática '
          'de dimensiones compatibles.',
    );
  }

  final decoded = decoder.decodeFrame(0);

  if (decoded == null) {
    throw const FormatException(
      'No se pudo abrir la fotografía.',
    );
  }

  // Aplicar la orientación de la fotografía.

  final original = img.bakeOrientation(
    decoded,
  );

  return [
    for (final crop in ProfilePhotoCrop.values)
      _prepareCrop(original, crop),
  ];
}

// ==================================================
// RECORTAR Y COMPRIMIR
// ==================================================

Uint8List _prepareCrop(
    img.Image original,
    ProfilePhotoCrop crop,
    ) {
  final rect = profileCropRect(
    width: original.width,
    height: original.height,
    crop: crop,
  );

  final cropped = img.copyCrop(
    original,
    x: rect.x,
    y: rect.y,
    width: rect.size,
    height: rect.size,
  );

  final resized = img.copyResize(
    cropped,
    width: profilePhotoSize,
    height: profilePhotoSize,
    interpolation: img.Interpolation.linear,
  );

  // Crear una imagen nueva sin copiar
  // EXIF, GPS ni otros metadatos originales.

  final clean = img.Image(
    width: profilePhotoSize,
    height: profilePhotoSize,
    numChannels: 3,
  );

  img.fill(
    clean,
    color: img.ColorRgb8(255, 255, 255),
  );

  img.compositeImage(
    clean,
    resized,
  );

  // Reducir calidad progresivamente hasta
  // alcanzar el tamaño máximo permitido.

  for (final quality in [
    88,
    78,
    68,
    58,
    48,
    38,
    28,
    18,
  ]) {
    final jpeg = img.encodeJpg(
      clean,
      quality: quality,
    );

    if (jpeg.length <=
        profilePhotoMaxOutputBytes) {
      return jpeg;
    }
  }

  throw const FormatException(
    'No se pudo comprimir la fotografía.',
  );
}