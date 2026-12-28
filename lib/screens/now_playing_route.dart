import 'package:flutter/material.dart';

import '../skins/skin_slot.dart';
import 'now_playing_screen.dart';

/// El reproductor a pantalla completa (móvil), subiendo desde abajo.
Route<void> nowPlayingRoute() => PageRouteBuilder<void>(
      pageBuilder: (context, animation, secondaryAnimation) => SkinSlot(
        skinned: (context, skin) => skin.nowPlaying(context),
        original: (_) => const NowPlayingScreen(),
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) => SlideTransition(
        position: animation.drive(
          Tween(begin: const Offset(0, 1), end: Offset.zero).chain(CurveTween(curve: Curves.easeInOutCubic)),
        ),
        child: child,
      ),
    );
