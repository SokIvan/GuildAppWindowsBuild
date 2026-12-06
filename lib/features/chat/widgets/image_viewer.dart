import 'package:flutter/material.dart';
import '../../../core/util/download.dart';

class ImageViewerDialog extends StatelessWidget {
  final String baseUrl;
  final String imageUrl;

  const ImageViewerDialog({
    super.key,
    required this.baseUrl,
    required this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final full = '$baseUrl$imageUrl';
    final download = '$full?download=1';
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Image.network(
                  full,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white70,
                    size: 60,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            child: SafeArea(
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: IconButton(
                icon: const Icon(Icons.download, color: Colors.white),
                onPressed: () => openDownload(context, download),
              ),
            ),
          ),
        ],
      ),
    );
  }
}