import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

Future<String?> showImageCropDialog({
  required BuildContext context,
  required Uint8List bytes,
  required String title,
  required double aspectRatio,
  bool transparentPng = false,
  int outputWidth = 1400,
}) async {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('This image format could not be read.');
  }
  final oriented = img.bakeOrientation(decoded);
  if (!context.mounted) return null;
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ImageCropDialog(
      image: oriented,
      title: title,
      aspectRatio: aspectRatio,
      transparentPng: transparentPng,
      outputWidth: outputWidth,
    ),
  );
}

class _ImageCropDialog extends StatefulWidget {
  const _ImageCropDialog({
    required this.image,
    required this.title,
    required this.aspectRatio,
    required this.transparentPng,
    required this.outputWidth,
  });

  final img.Image image;
  final String title;
  final double aspectRatio;
  final bool transparentPng;
  final int outputWidth;

  @override
  State<_ImageCropDialog> createState() => _ImageCropDialogState();
}

class _ImageCropDialogState extends State<_ImageCropDialog> {
  double _horizontal = .5;
  double _vertical = .5;
  Uint8List? _preview;

  ({double width, double height}) _cropSize() {
    final source = widget.image;
    var width = source.width.toDouble();
    var height = width / widget.aspectRatio;
    if (height > source.height) {
      height = source.height.toDouble();
      width = height * widget.aspectRatio;
    }
    return (width: width, height: height);
  }

  img.Image _crop() {
    final size = _cropSize();
    final width = size.width.round();
    final height = size.height.round();
    final left = ((widget.image.width - size.width) * _horizontal).round();
    final top = ((widget.image.height - size.height) * _vertical).round();
    return img.copyCrop(
      widget.image,
      x: left.clamp(0, widget.image.width - width).toInt(),
      y: top.clamp(0, widget.image.height - height).toInt(),
      width: width.clamp(1, widget.image.width).toInt(),
      height: height.clamp(1, widget.image.height).toInt(),
    );
  }

  Uint8List _encodePreview() =>
      Uint8List.fromList(img.encodeJpg(_crop(), quality: 75));

  void _dragImage(DragUpdateDetails details, double frameWidth) {
    final size = _cropSize();
    final availableX = widget.image.width - size.width;
    final availableY = widget.image.height - size.height;
    setState(() {
      if (availableX > 0) {
        _horizontal =
            (_horizontal -
                    details.delta.dx * size.width / (frameWidth * availableX))
                .clamp(0.0, 1.0);
      }
      if (availableY > 0) {
        final frameHeight = frameWidth / widget.aspectRatio;
        _vertical =
            (_vertical -
                    details.delta.dy * size.height / (frameHeight * availableY))
                .clamp(0.0, 1.0);
      }
      _preview = _encodePreview();
    });
  }

  String _apply() {
    var cropped = _crop();
    if (cropped.width > widget.outputWidth) {
      cropped = img.copyResize(cropped, width: widget.outputWidth);
    }
    final encoded = widget.transparentPng
        ? img.encodePng(cropped, level: 7)
        : img.encodeJpg(cropped, quality: 88);
    final mime = widget.transparentPng ? 'image/png' : 'image/jpeg';
    return 'data:$mime;base64,${base64Encode(encoded)}';
  }

  @override
  Widget build(BuildContext context) {
    final previewWidth = (MediaQuery.sizeOf(context).width - 72)
        .clamp(220, 500)
        .toDouble();
    final frameWidth = widget.aspectRatio >= 2.5
        ? previewWidth
        : (previewWidth < 330 ? previewWidth : 330.0);
    final frameHeight = frameWidth / widget.aspectRatio;
    _preview ??= _encodePreview();
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: frameWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Drag the image inside the frame to position the crop.'),
            const SizedBox(height: 14),
            Center(
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (details) => _dragImage(details, frameWidth),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      _preview!,
                      width: frameWidth,
                      height: frameHeight,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _apply()),
          child: const Text('Use this crop'),
        ),
      ],
    );
  }
}
