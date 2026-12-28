import 'package:flutter/material.dart';

import 'gota_path.dart';

/// Iconos propios de trazo redondo (24x24). [fill] va relleno; [stroke], a línea.
enum GotaIcons {
  play(fill: 'M8 5.2C8 4 9.3 3.3 10.3 4L19.5 10.5C20.5 11.2 20.5 12.8 19.5 13.5L10.3 20C9.3 20.7 8 20 8 18.8Z'),
  pause(
      fill: 'M8 4H8.6A2 2 0 0 1 10.6 6V18A2 2 0 0 1 8.6 20H8A2 2 0 0 1 6 18V6A2 2 0 0 1 8 4Z'
          'M15.4 4H16A2 2 0 0 1 18 6V18A2 2 0 0 1 16 20H15.4A2 2 0 0 1 13.4 18V6A2 2 0 0 1 15.4 4Z'),
  next(
      fill: 'M5 6.2C5 5 6.2 4.4 7.1 5L15 10.7C15.9 11.4 15.9 12.6 15 13.3L7.1 19C6.2 19.6 5 19 5 17.8Z',
      stroke: 'M19 5.5V18.5'),
  previous(
      fill: 'M19 6.2C19 5 17.8 4.4 16.9 5L9 10.7C8.1 11.4 8.1 12.6 9 13.3L16.9 19C17.8 19.6 19 19 19 17.8Z',
      stroke: 'M5 5.5V18.5'),
  home(stroke: 'M4 11.5L12 4.5L20 11.5V18.5C20 19.6 19.3 20 18.5 20H5.5C4.7 20 4 19.6 4 18.5Z'),
  add(stroke: 'M12 5V19M5 12H19'),
  bars(stroke: 'M4 4.5H20M7 4.5V12M12 4.5V19.5M17 4.5V15', width: 2.6),
  back(stroke: 'M14.5 5.5L8 12L14.5 18.5'),
  forward(stroke: 'M9.5 5.5L16 12L9.5 18.5'),
  down(stroke: 'M5.5 9L12 15.5L18.5 9'),
  dots(
      fill: 'M3.6 12A1.9 1.9 0 1 1 7.4 12A1.9 1.9 0 1 1 3.6 12ZM10.1 12A1.9 1.9 0 1 1 13.9 12A1.9 1.9 0 1 1 10.1 12Z'
          'M16.6 12A1.9 1.9 0 1 1 20.4 12A1.9 1.9 0 1 1 16.6 12Z'),
  queue(stroke: 'M4 7H20M4 12H20M4 17H12'),
  shuffle(
      stroke: 'M4 7H7C12 7 12 17 17 17H20M4 17H7C8.5 17 9.5 16.2 10.3 15M13.7 9C14.5 7.8 15.5 7 17 7H20'
          'M17.5 4.5L20 7L17.5 9.5M17.5 14.5L20 17L17.5 19.5'),
  search(stroke: 'M5 11A6 6 0 1 1 17 11A6 6 0 1 1 5 11ZM15.5 15.5L20 20'),
  download(stroke: 'M12 4.5V15M7.5 11L12 15.5L16.5 11M5 19.5H19'),
  check(stroke: 'M5.5 12.5L10 17L18.5 7.5'),
  close(stroke: 'M6 6L18 18M18 6L6 18'),
  drop(
      stroke: 'M12 3.5C12 3.5 5.5 10.3 5.5 14.7A6.5 6.5 0 0 0 18.5 14.7C18.5 10.3 12 3.5 12 3.5Z'
          'M12 17.5A3 3 0 0 1 9 14.5'),
  inbox(
      stroke: 'M4 13H8.5C8.5 17 15.5 17 15.5 13H20M4 13L6.5 5.5H17.5L20 13V18C20 19 19.3 19.5 18.5 19.5'
          'H5.5C4.7 19.5 4 19 4 18Z'),
  // Los que el boceto no necesitaba, con el mismo trazo.
  settings(stroke: 'M4 7.5H11M17 7.5H20M4 16.5H7M13 16.5H20M11 7.5A3 3 0 1 1 17 7.5A3 3 0 1 1 11 7.5ZM7 16.5A3 3 0 1 1 13 16.5A3 3 0 1 1 7 16.5Z'),
  bell(stroke: 'M6 16.5V11A6 6 0 0 1 18 11V16.5L19.5 18H4.5ZM10 20.5C11 21.5 13 21.5 14 20.5'),
  friends(
      stroke: 'M5.7 8.5A3.3 3.3 0 1 1 12.3 8.5A3.3 3.3 0 1 1 5.7 8.5ZM3 19.5C3 12.8 15 12.8 15 19.5'
          'M15.5 5.4A3.3 3.3 0 0 1 15.5 11.6M18 14.6C20 15.5 21 17.2 21 19.5'),
  history(stroke: 'M4.5 12A7.5 7.5 0 1 0 7 6.4L4.5 8.8M4.5 4.5V8.8H8.8M12 8V12.4L15 14'),
  spark(stroke: 'M11 4C11.8 9.3 13.7 11.2 19 12C13.7 12.8 11.8 14.7 11 20C10.2 14.7 8.3 12.8 3 12C8.3 11.2 10.2 9.3 11 4Z'),
  compass(stroke: 'M4 12A8 8 0 1 1 20 12A8 8 0 1 1 4 12ZM15.5 8.5L13.5 13.5L8.5 15.5L10.5 10.5Z'),
  lyrics(stroke: 'M5 5H19C19.6 5 20 5.5 20 6V15C20 15.6 19.6 16 19 16H12L7.5 19.8V16H5C4.5 16 4 15.6 4 15V6C4 5.5 4.5 5 5 5ZM8 9H16M8 12.3H13'),
  refresh(stroke: 'M19.5 12A7.5 7.5 0 1 1 17 6.4L19.5 8.8M19.5 4.5V8.8H15.2'),
  pencil(stroke: 'M5 19L6 15L16 5C17 4 18.5 4.2 19.3 5C20 5.8 20 7 19 8L9 18Z'),
  trash(stroke: 'M5 7H19M9.5 7V4.5H14.5V7M7 7L8 19.5H16L17 7M10.5 10.5V16M13.5 10.5V16'),
  sort(stroke: 'M7 5V19M3.8 15.8L7 19L10.2 15.8M17 19V5M13.8 8.2L17 5L20.2 8.2'),
  link(stroke: 'M10 14L14 10M8.5 11L6 13.5A3.2 3.2 0 0 0 10.5 18L13 15.5M15.5 13L18 10.5A3.2 3.2 0 0 0 13.5 6L11 8.5'),
  paste(stroke: 'M9 5H6.5V20H17.5V5H15M9 3.5H15V7H9Z'),
  folder(stroke: 'M4 6H10L12 8.5H20V18.5H4Z'),
  image(stroke: 'M4.5 5H19.5V19H4.5ZM4.5 16L9.5 11.5L13 14.5L15.5 12.5L19.5 16M14.5 8.5A1.2 1.2 0 1 1 16.9 8.5A1.2 1.2 0 1 1 14.5 8.5Z'),
  mix(stroke: 'M4 8C8 8 8 16 12 16H20M4 16C8 16 8 8 12 8H20'),
  playlistAdd(stroke: 'M4 7H18M4 12H12M4 17H10M17 12V20M13 16H21'),
  volume(stroke: 'M4 9.5V14.5H7.5L12 18.5V5.5L7.5 9.5ZM15.5 9C17 10.5 17 13.5 15.5 15M18 6.5C21 9.5 21 14.5 18 17.5'),
  mini(stroke: 'M4 5H20V19H4ZM12 12H17V16H12Z'),
  panel(stroke: 'M4 5H20V19H4ZM14 5V19'),
  grip(stroke: 'M5 9H19M5 15H19');

  const GotaIcons({this.fill, this.stroke, this.width = 2.1});

  final String? fill;
  final String? stroke;
  final double width;
}

class GotaIcon extends StatelessWidget {
  final GotaIcons icon;
  final double size;

  /// null: el del `IconTheme`.
  final Color? color;

  const GotaIcon(this.icon, {super.key, this.size = 24, this.color});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _IconPainter(icon, color ?? IconTheme.of(context).color ?? Colors.black),
      );
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color);
  final GotaIcons icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final fill = icon.fill, stroke = icon.stroke;
    if (fill != null) canvas.drawPath(gotaPath(fill), Paint()..color = color);
    if (stroke != null) {
      canvas.drawPath(
        gotaPath(stroke),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = icon.width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.icon != icon || old.color != color;
}
