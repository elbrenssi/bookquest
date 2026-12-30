import 'package:material_ui/material_ui.dart';

/// A layered icon tile with a raised face and offset base.
class DepthIcon extends StatelessWidget {
  const DepthIcon(
    this.icon, {
    super.key,
    this.color = const Color(0xFF4567D4),
    this.size = 48,
  });
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size + 5,
    child: Stack(
      children: [
        Positioned(
          left: 2,
          right: 2,
          top: 5,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(color, Colors.black, .35),
              borderRadius: BorderRadius.circular(size * .26),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: .28),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: 5,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color.lerp(color, Colors.white, .3)!, color],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(size * .26),
              border: Border.all(color: Colors.white.withValues(alpha: .30)),
            ),
            child: Center(
              child: Icon(icon, color: Colors.white, size: size * .5),
            ),
          ),
        ),
      ],
    ),
  );
}
