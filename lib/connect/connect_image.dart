import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'connect_api.dart';

class ConnectImage extends StatefulWidget {
  const ConnectImage({
    super.key,
    required this.api,
    required this.path,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  final ConnectApi api;
  final String path;
  final Widget fallback;
  final BoxFit fit;

  @override
  State<ConnectImage> createState() => _ConnectImageState();
}

class _ConnectImageState extends State<ConnectImage> {
  late final _bytes = widget.api.image(widget.path);

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _bytes,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (bytes == null) return widget.fallback;
      return Image.memory(bytes, fit: widget.fit, errorBuilder: (_, _, _) => widget.fallback);
    },
  );
}
