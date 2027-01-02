import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Reusable PDF Zoom & Pan wrapper with toolbar (`-`, Slider, `%`, `+`, `Reset`)
/// and trackpad/pinch `InteractiveViewer` support (50% to 250%).
class AppPdfZoomPreview extends StatefulWidget {
  final Widget child;
  final double initialZoom;
  final ValueChanged<double>? onZoomChanged;
  final Widget? leading;
  final List<Widget> trailing;
  final EdgeInsetsGeometry toolbarPadding;

  const AppPdfZoomPreview({
    super.key,
    required this.child,
    this.initialZoom = 1.0,
    this.onZoomChanged,
    this.leading,
    this.trailing = const [],
    this.toolbarPadding =
        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
  });

  @override
  State<AppPdfZoomPreview> createState() => _AppPdfZoomPreviewState();
}

class _AppPdfZoomPreviewState extends State<AppPdfZoomPreview> {
  static const double _minZoom = 0.5;
  static const double _maxZoom = 2.5;

  late final TransformationController _transformController;
  late double _zoom;

  @override
  void initState() {
    super.initState();
    _zoom = widget.initialZoom.clamp(_minZoom, _maxZoom);
    _transformController = TransformationController(
      _matrixForScale(_zoom),
    );
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  Matrix4 _matrixForScale(double scale) {
    return Matrix4.diagonal3Values(scale, scale, 1.0);
  }

  void _setZoom(double nextZoom) {
    final clamped = nextZoom.clamp(_minZoom, _maxZoom);
    setState(() {
      _zoom = clamped;
      _transformController.value = _matrixForScale(clamped);
    });
    widget.onZoomChanged?.call(clamped);
  }

  void _resetZoom() {
    setState(() {
      _zoom = 1.0;
      _transformController.value = Matrix4.identity();
    });
    widget.onZoomChanged?.call(1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: widget.toolbarPadding,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.05),
            border: Border(
              bottom: BorderSide(
                color: AppColors.dividerLine(context, alpha: 0.16),
              ),
            ),
          ),
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              final showSlider = constraints.maxWidth >= 460;
              return Row(
                children: [
                  if (widget.leading != null) ...[
                    widget.leading!,
                    const Spacer(),
                  ] else
                    const Spacer(),
                  IconButton(
                    tooltip: 'Zoom Out (-15%)',
                    icon: const Icon(Icons.zoom_out_rounded, size: 18),
                    visualDensity: VisualDensity.compact,
                    onPressed: _zoom > _minZoom + 0.01
                        ? () => _setZoom(_zoom - 0.15)
                        : null,
                  ),
                  if (showSlider)
                    SizedBox(
                      width: 110,
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2.5,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 12,
                          ),
                        ),
                        child: Slider(
                          value: _zoom,
                          min: _minZoom,
                          max: _maxZoom,
                          onChanged: _setZoom,
                        ),
                      ),
                    ),
                  InkWell(
                    onTap: _resetZoom,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Text(
                        '${(_zoom * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Zoom In (+15%)',
                    icon: const Icon(Icons.zoom_in_rounded, size: 18),
                    visualDensity: VisualDensity.compact,
                    onPressed: _zoom < _maxZoom - 0.01
                        ? () => _setZoom(_zoom + 0.15)
                        : null,
                  ),
                  TextButton.icon(
                    onPressed: (_zoom - 1.0).abs() > 0.01 ? _resetZoom : null,
                    icon: const Icon(Icons.fit_screen_rounded, size: 15),
                    label: const Text(
                      'Reset',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                  ...widget.trailing,
                ],
              );
            },
          ),
        ),
        Expanded(
          child: InteractiveViewer(
            transformationController: _transformController,
            minScale: _minZoom,
            maxScale: _maxZoom,
            boundaryMargin: const EdgeInsets.all(60),
            onInteractionEnd: (_) {
              final scale = _transformController.value.getMaxScaleOnAxis();
              final clamped = scale.clamp(_minZoom, _maxZoom);
              if ((clamped - _zoom).abs() > 0.01) {
                setState(() => _zoom = clamped);
                widget.onZoomChanged?.call(clamped);
              }
            },
            child: widget.child,
          ),
        ),
      ],
    );
  }
}

