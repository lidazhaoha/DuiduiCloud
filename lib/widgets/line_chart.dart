import 'dart:ui' as ui;

import 'package:bett_box/common/color.dart';
import 'package:material_ui/material_ui.dart';

class Point {
  final double x;
  final double y;

  const Point(this.x, this.y);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Point && other.x == x && other.y == y);
  }

  @override
  int get hashCode => Object.hash(x, y);
}

bool _pointsEqual(List<Point> a, List<Point> b) {
  if (identical(a, b)) return true;
  final length = a.length;
  if (length != b.length) return false;
  for (var i = 0; i < length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

class LineChart extends StatefulWidget {
  final List<Point> points;
  final Color color;
  final Duration duration;
  final bool gradient;

  const LineChart({
    super.key,
    this.gradient = false,
    required this.points,
    required this.color,
    this.duration = Duration.zero,
  });

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  List<Point> prevPoints = const [];
  List<Point> points = const [];

  bool get _hasAnimation => widget.duration > Duration.zero;

  @override
  void initState() {
    super.initState();
    points = widget.points;
    prevPoints = points;

    if (_hasAnimation) {
      _controller = AnimationController(vsync: this, duration: widget.duration);
    }
  }

  @override
  void didUpdateWidget(LineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.duration != oldWidget.duration) {
      if (_hasAnimation) {
        final controller = _controller;
        if (controller == null) {
          _controller = AnimationController(
            vsync: this,
            duration: widget.duration,
          );
        } else {
          controller.duration = widget.duration;
        }
      } else {
        _controller?.dispose();
        _controller = null;
      }
    }

    if (!_pointsEqual(widget.points, points)) {
      prevPoints = points;
      points = widget.points;

      if (_hasAnimation) {
        _controller?.forward(from: 0);
      } else {
        setState(() {});
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (!_hasAnimation || controller == null) {
      return RepaintBoundary(
        child: CustomPaint(
          painter: LineChartPainter(
            prevPoints: points,
            points: points,
            progress: 1.0,
            gradient: widget.gradient,
            color: widget.color,
            hasAnimation: false,
          ),
          child: const SizedBox.expand(),
        ),
      );
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: controller.view,
        child: const SizedBox.expand(),
        builder: (_, child) {
          return CustomPaint(
            painter: LineChartPainter(
              prevPoints: prevPoints,
              points: points,
              progress: controller.value,
              gradient: widget.gradient,
              color: widget.color,
              hasAnimation: true,
            ),
            child: child,
          );
        },
      ),
    );
  }
}

class LineChartPainter extends CustomPainter {
  static final Path _strokePath = Path();
  static final Path _fillPath = Path();
  static final Paint _strokePaint = Paint()
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;
  static final Paint _fillPaint = Paint()..style = PaintingStyle.fill;

  static Color? _cachedShaderColor;
  static double _cachedShaderWidth = -1;
  static double _cachedShaderHeight = -1;
  static ui.Shader? _cachedShader;

  final List<Point> prevPoints;
  final List<Point> points;
  final double progress;
  final Color color;
  final bool gradient;
  final bool hasAnimation;

  LineChartPainter({
    required this.prevPoints,
    required this.points,
    required this.progress,
    required this.color,
    required this.gradient,
    this.hasAnimation = true,
  });

  static ui.Shader _resolveShader(Color color, double width, double height) {
    final existing = _cachedShader;
    if (existing != null &&
        _cachedShaderColor == color &&
        _cachedShaderWidth == width &&
        _cachedShaderHeight == height) {
      return existing;
    }
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [color.opacity38, color.opacity10],
    ).createShader(Rect.fromLTWH(0, 0, width, height));
    _cachedShaderColor = color;
    _cachedShaderWidth = width;
    _cachedShaderHeight = height;
    _cachedShader = shader;
    return shader;
  }

  List<Point> getRenderPoints(List<Point> points) {
    final length = points.length;
    if (length == 0) return const [];
    double maxX = points[0].x;
    double minX = maxX;
    double maxY = points[0].y;
    double minY = maxY;

    for (var i = 1; i < length; i++) {
      final point = points[i];
      if (point.x > maxX) maxX = point.x;
      if (point.x < minX) minX = point.x;
      if (point.y > maxY) maxY = point.y;
      if (point.y < minY) minY = point.y;
    }

    final spanX = maxX - minX;
    final spanY = maxY - minY;
    final invSpanX = spanX > 0 ? 1.0 / spanX : 0.0;
    final invSpanY = spanY > 0 ? 1.0 / spanY : 0.0;

    return List<Point>.generate(length, (i) {
      final e = points[i];
      return Point(
        spanX > 0 ? (e.x - minX) * invSpanX : 0.0,
        spanY > 0 ? (e.y - minY) * invSpanY : 0.0,
      );
    }, growable: false);
  }

  List<Point> getInterpolatePoints(
    List<Point> prevPoints,
    List<Point> points,
    double t,
  ) {
    final renderPrevPoints = getRenderPoints(prevPoints);
    final renderPoints = getRenderPoints(points);
    final prevLen = renderPrevPoints.length;

    return List<Point>.generate(renderPoints.length, (i) {
      final curr = renderPoints[i];
      if (i >= prevLen) {
        return curr;
      }
      final prev = renderPrevPoints[i];
      return Point(
        prev.x + (curr.x - prev.x) * t,
        prev.y + (curr.y - prev.y) * t,
      );
    }, growable: false);
  }

  static void _writeNormalizedPointsToPath(
    Path target,
    List<Point> normalizedPoints,
    Size size,
  ) {
    target.reset();
    final length = normalizedPoints.length;
    if (length == 0) return;

    final width = size.width;
    final height = size.height;
    final first = normalizedPoints[0];
    target.moveTo(first.x * width, (1.0 - first.y) * height);

    for (var i = 1; i < length - 1; i++) {
      final currentPoint = normalizedPoints[i];
      final nextPoint = normalizedPoints[i + 1];
      final midX = (currentPoint.x + nextPoint.x) * 0.5;
      final midY = (currentPoint.y + nextPoint.y) * 0.5;

      target.quadraticBezierTo(
        currentPoint.x * width,
        (1.0 - currentPoint.y) * height,
        midX * width,
        (1.0 - midY) * height,
      );
    }

    final last = normalizedPoints[length - 1];
    target.lineTo(last.x * width, (1.0 - last.y) * height);
  }

  static void _writeDirectPointsToPath(
    Path target,
    List<Point> rawPoints,
    Size size,
  ) {
    target.reset();
    final length = rawPoints.length;
    if (length == 0) return;

    double maxX = rawPoints[0].x;
    double minX = maxX;
    double maxY = rawPoints[0].y;
    double minY = maxY;

    for (var i = 1; i < length; i++) {
      final point = rawPoints[i];
      if (point.x > maxX) maxX = point.x;
      if (point.x < minX) minX = point.x;
      if (point.y > maxY) maxY = point.y;
      if (point.y < minY) minY = point.y;
    }

    final spanX = maxX - minX;
    final spanY = maxY - minY;
    final invSpanX = spanX > 0 ? 1.0 / spanX : 0.0;
    final invSpanY = spanY > 0 ? 1.0 / spanY : 0.0;
    final width = size.width;
    final height = size.height;

    double mapX(Point p) => (spanX > 0 ? (p.x - minX) * invSpanX : 0.0) * width;
    double mapY(Point p) =>
        (1.0 - (spanY > 0 ? (p.y - minY) * invSpanY : 0.0)) * height;

    final first = rawPoints[0];
    target.moveTo(mapX(first), mapY(first));

    if (length > 2) {
      var currX = mapX(rawPoints[1]);
      var currY = mapY(rawPoints[1]);
      for (var i = 1; i < length - 1; i++) {
        final next = rawPoints[i + 1];
        final nextX = mapX(next);
        final nextY = mapY(next);
        target.quadraticBezierTo(
          currX,
          currY,
          (currX + nextX) * 0.5,
          (currY + nextY) * 0.5,
        );
        currX = nextX;
        currY = nextY;
      }
    }

    final last = rawPoints[length - 1];
    target.lineTo(mapX(last), mapY(last));
  }

  Path getPath(List<Point> points, Size size) {
    final path = Path();
    _writeNormalizedPointsToPath(path, points, size);
    return path;
  }

  Path getAnimatedPath(Size size) {
    final interpolatedPoints = getInterpolatePoints(
      prevPoints,
      points,
      progress,
    );
    return getPath(interpolatedPoints, size);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.isEmpty) return;

    const strokeWidth = 2.0;
    final chartSize = Size(size.width, size.height * 0.7);

    if (!hasAnimation || progress >= 1.0) {
      _writeDirectPointsToPath(_strokePath, points, chartSize);
    } else {
      final interpolatedPoints = getInterpolatePoints(
        prevPoints,
        points,
        progress,
      );
      _writeNormalizedPointsToPath(_strokePath, interpolatedPoints, chartSize);
    }

    if (gradient) {
      final bottomY = size.height + strokeWidth * 2;
      _fillPath
        ..reset()
        ..addPath(_strokePath, Offset.zero)
        ..lineTo(size.width, bottomY)
        ..lineTo(0, bottomY)
        ..close();

      _fillPaint.shader = _resolveShader(color, size.width, bottomY);
      canvas.drawPath(_fillPath, _fillPaint);
    }

    _strokePaint.color = color;
    canvas.drawPath(_strokePath, _strokePaint);
  }

  @override
  bool shouldRepaint(covariant LineChartPainter oldDelegate) {
    if (oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.gradient != gradient ||
        oldDelegate.hasAnimation != hasAnimation) {
      return true;
    }
    if (!_pointsEqual(oldDelegate.points, points)) {
      return true;
    }
    if (hasAnimation && progress < 1.0) {
      return !_pointsEqual(oldDelegate.prevPoints, prevPoints);
    }
    return false;
  }
}

/// 怼怼云双色霓虹实时曲线图（荧光薄荷青下行 + 樱花粉上行 + 水平虚线网格 + 端点微光）
class AuroraDualLineChart extends StatelessWidget {
  final List<Point> downPoints;
  final List<Point> upPoints;
  final Color downColor;
  final Color upColor;
  final bool isDark;

  const AuroraDualLineChart({
    super.key,
    required this.downPoints,
    required this.upPoints,
    this.downColor = duiduiMintNeon,
    this.upColor = duiduiSakuraPink,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _AuroraDualLineChartPainter(
          downPoints: downPoints,
          upPoints: upPoints,
          downColor: downColor,
          upColor: upColor,
          isDark: isDark,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _AuroraDualLineChartPainter extends CustomPainter {
  final List<Point> downPoints;
  final List<Point> upPoints;
  final Color downColor;
  final Color upColor;
  final bool isDark;

  const _AuroraDualLineChartPainter({
    required this.downPoints,
    required this.upPoints,
    required this.downColor,
    required this.upColor,
    required this.isDark,
  });

  Path _buildSmoothPath(
    List<Point> pts,
    Size size,
    double topPad,
    double bottomPad,
    double maxY,
  ) {
    final path = Path();
    if (pts.isEmpty) return path;
    final usableH = (size.height - topPad - bottomPad).clamp(1.0, size.height);
    final count = pts.length;
    final denomX = count > 1 ? (count - 1).toDouble() : 1.0;

    double mapX(int i) => (i / denomX) * size.width;
    double mapY(double y) {
      final norm = maxY > 0 ? (y / maxY).clamp(0.0, 1.0) : 0.0;
      return topPad + (1.0 - norm) * usableH;
    }

    path.moveTo(mapX(0), mapY(pts[0].y));
    if (count > 2) {
      var cx = mapX(1);
      var cy = mapY(pts[1].y);
      for (var i = 1; i < count - 1; i++) {
        final nx = mapX(i + 1);
        final ny = mapY(pts[i + 1].y);
        path.quadraticBezierTo(cx, cy, (cx + nx) * 0.5, (cy + ny) * 0.5);
        cx = nx;
        cy = ny;
      }
    }
    path.lineTo(mapX(count - 1), mapY(pts.last.y));
    return path;
  }

  void _drawDashedLine(Canvas canvas, double y, double width, Paint paint) {
    const dashW = 5.0;
    const gapW = 5.0;
    double x = 0;
    while (x < width) {
      final end = (x + dashW) < width ? (x + dashW) : width;
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dashW + gapW;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    const topPad = 10.0;
    const bottomPad = 10.0;
    final baseY = size.height - bottomPad;

    // 1. 水平极细虚线网格
    final gridPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.09)
          : Colors.black.withValues(alpha: 0.06)
      ..strokeWidth = 1.0;
    for (final frac in const [0.18, 0.50, 0.82]) {
      final y = topPad + (baseY - topPad) * frac;
      _drawDashedLine(canvas, y, size.width, gridPaint);
    }

    // 2. 计算上下行统一纵轴最大值（避免抖动并留呼吸感）
    double maxY = 1024.0;
    for (final p in downPoints) {
      if (p.y > maxY) maxY = p.y;
    }
    for (final p in upPoints) {
      if (p.y > maxY) maxY = p.y;
    }
    maxY *= 1.15;

    // 3. 绘制樱花粉上行辅曲线
    if (upPoints.length >= 2) {
      final upPath = _buildSmoothPath(upPoints, size, topPad, bottomPad, maxY);
      final upStroke = Paint()
        ..color = upColor.withValues(alpha: isDark ? 0.88 : 0.80)
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(upPath, upStroke);
    }

    // 4. 绘制荧光薄荷青下行主曲线（柔和渐变填充 + 霓虹外光晕 + 锐利主线 + 末端发光圆点）
    if (downPoints.length >= 2) {
      final downPath = _buildSmoothPath(
        downPoints,
        size,
        topPad,
        bottomPad,
        maxY,
      );

      final fillPath = Path.from(downPath)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            downColor.withValues(alpha: isDark ? 0.24 : 0.18),
            downColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(fillPath, fillPaint);

      if (isDark) {
        final glowPaint = Paint()
          ..color = downColor.withValues(alpha: 0.32)
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4.0);
        canvas.drawPath(downPath, glowPaint);
      }

      final mainStroke = Paint()
        ..color = downColor
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(downPath, mainStroke);

      // 末端发光圆珠
      final lastNorm = maxY > 0 ? (downPoints.last.y / maxY).clamp(0.0, 1.0) : 0.0;
      final endPt = Offset(
        size.width - 3,
        topPad + (1.0 - lastNorm) * (baseY - topPad),
      );
      if (isDark) {
        canvas.drawCircle(
          endPt,
          7.0,
          Paint()
            ..color = downColor.withValues(alpha: 0.35)
            ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4.0),
        );
      }
      canvas.drawCircle(endPt, 3.6, Paint()..color = downColor);
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraDualLineChartPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.downColor != downColor ||
        oldDelegate.upColor != upColor ||
        !_pointsEqual(oldDelegate.downPoints, downPoints) ||
        !_pointsEqual(oldDelegate.upPoints, upPoints);
  }
}
