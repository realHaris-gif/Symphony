import 'package:flutter/material.dart';

class SymphonySkeletonLoader extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const SymphonySkeletonLoader({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8.0,
  });

  @override
  State<SymphonySkeletonLoader> createState() => _SymphonySkeletonLoaderState();
}

class _SymphonySkeletonLoaderState extends State<SymphonySkeletonLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  // Palette Constants matching the rest of the app
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.15, end: 0.35).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: colorVeniceBlue.withOpacity(_animation.value),
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}

/// A pre-built universal skeleton for standard list items matching Symphony's glassmorphic theme
class SymphonyListSkeletonItem extends StatelessWidget {
  const SymphonyListSkeletonItem({super.key});

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorMerino.withOpacity(0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.9), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: const [
          SymphonySkeletonLoader(width: 48, height: 48, borderRadius: 24),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SymphonySkeletonLoader(width: 140, height: 16, borderRadius: 6),
                SizedBox(height: 8),
                SymphonySkeletonLoader(width: 90, height: 12, borderRadius: 6),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A pre-built universal skeleton for profile header cards matching Symphony's glassmorphic theme
class SymphonyProfileSkeletonCard extends StatelessWidget {
  const SymphonyProfileSkeletonCard({super.key});

  static const Color colorMerino = Color(0xFFF5EEDD);
  static const Color colorRockBlue = Color(0xFF84B3CE);
  static const Color colorVeniceBlue = Color(0xFF16587B);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorMerino.withOpacity(0.9),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: const [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SymphonySkeletonLoader(width: 120, height: 18, borderRadius: 6),
              SizedBox(height: 8),
              SymphonySkeletonLoader(width: 160, height: 12, borderRadius: 6),
            ],
          ),
          SymphonySkeletonLoader(width: 70, height: 28, borderRadius: 14),
        ],
      ),
    );
  }
}