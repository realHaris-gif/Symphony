import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/firebase_service.dart';

void showResonancePicker(BuildContext context, Function(String) onStateChanged) {
  final service = FirebaseService();
  
  const Color colorMerino = Color(0xFFF5EEDD);
  const Color colorRockBlue = Color(0xFF84B3CE);
  const Color colorVeniceBlue = Color(0xFF16587B);

  final states = [
    'Available',
    'Deep Focus',
    'Studying',
    'Working',
    'Walking',
    'Busy',
    'Winding Down',
    'Sleeping',
  ];

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (context) => _ResonancePickerContent(
      states: states,
      colorMerino: colorMerino,
      colorRockBlue: colorRockBlue,
      colorVeniceBlue: colorVeniceBlue,
      onStateChanged: onStateChanged,
      service: service,
    ),
  );
}

class _ResonancePickerContent extends StatefulWidget {
  final List<String> states;
  final Color colorMerino;
  final Color colorRockBlue;
  final Color colorVeniceBlue;
  final Function(String) onStateChanged;
  final FirebaseService service;

  const _ResonancePickerContent({
    required this.states,
    required this.colorMerino,
    required this.colorRockBlue,
    required this.colorVeniceBlue,
    required this.onStateChanged,
    required this.service,
  });

  @override
  State<_ResonancePickerContent> createState() => _ResonancePickerContentState();
}

class _ResonancePickerContentState extends State<_ResonancePickerContent>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _slideAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  Set<String> _hoveredStates = {};
  String? _selectedState;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _slideAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );

    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _selectState(String state) async {
    HapticFeedback.mediumImpact();
    setState(() {
      _selectedState = state;
    });

    try {
      await widget.service.updateResonanceState(state);
      widget.onStateChanged(state);
      
      if (mounted) {
        await Future.delayed(const Duration(milliseconds: 200));
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('Error updating resonance: $e');
      if (mounted) {
        setState(() {
          _selectedState = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _slideAnimation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, (1 - _slideAnimation.value) * 100),
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
          ),
        );
      },
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
          child: Container(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 24,
              bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
            ),
            decoration: BoxDecoration(
              color: widget.colorMerino.withOpacity(0.96),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border.all(color: Colors.white.withOpacity(0.95), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 40,
                  offset: const Offset(0, -15),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: widget.colorVeniceBlue.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Select Resonance State',
                  style: TextStyle(
                    color: widget.colorVeniceBlue,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose how you\'re feeling right now',
                  style: TextStyle(
                    color: widget.colorVeniceBlue.withOpacity(0.6),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: List.generate(widget.states.length, (index) {
                    final state = widget.states[index];
                    final isSelected = _selectedState == state;
                    final isHovered = _hoveredStates.contains(state);

                    return _ResonanceChip(
                      label: state,
                      isSelected: isSelected,
                      isHovered: isHovered,
                      colorRockBlue: widget.colorRockBlue,
                      colorVeniceBlue: widget.colorVeniceBlue,
                      onTap: () => _selectState(state),
                      onHover: (hovered) {
                        setState(() {
                          if (hovered) {
                            _hoveredStates.add(state);
                          } else {
                            _hoveredStates.remove(state);
                          }
                        });
                      },
                    );
                  }),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResonanceChip extends StatefulWidget {
  final String label;
  final bool isSelected;
  final bool isHovered;
  final Color colorRockBlue;
  final Color colorVeniceBlue;
  final VoidCallback onTap;
  final Function(bool) onHover;

  const _ResonanceChip({
    required this.label,
    required this.isSelected,
    required this.isHovered,
    required this.colorRockBlue,
    required this.colorVeniceBlue,
    required this.onTap,
    required this.onHover,
  });

  @override
  State<_ResonanceChip> createState() => _ResonanceChipState();
}

class _ResonanceChipState extends State<_ResonanceChip>
    with SingleTickerProviderStateMixin {
  late AnimationController _tapController;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _tapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _tapController, curve: Curves.easeInOutCubic),
    );
  }

  @override
  void dispose() {
    _tapController.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails _) {
    _tapController.forward();
  }

  void _handleTapUp(TapUpDetails _) {
    _tapController.reverse();
    widget.onTap();
  }

  void _handleTapCancel() {
    _tapController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      child: MouseRegion(
        onEnter: (_) => widget.onHover(true),
        onExit: (_) => widget.onHover(false),
        child: ScaleTransition(
          scale: _scaleAnim,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: widget.isSelected
                  ? widget.colorVeniceBlue
                  : Colors.white.withOpacity(
                      widget.isHovered ? 0.85 : 0.7,
                    ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: widget.isSelected
                    ? widget.colorVeniceBlue
                    : widget.colorRockBlue.withOpacity(
                        widget.isHovered ? 0.8 : 0.5,
                      ),
                width: widget.isSelected ? 2 : 1.2,
              ),
              boxShadow: [
                if (widget.isSelected)
                  BoxShadow(
                    color: widget.colorVeniceBlue.withOpacity(0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                if (widget.isHovered && !widget.isSelected)
                  BoxShadow(
                    color: widget.colorRockBlue.withOpacity(0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
              ],
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                color: widget.isSelected
                    ? Colors.white
                    : widget.colorVeniceBlue,
                fontWeight: FontWeight.w600,
                fontSize: widget.isSelected ? 14 : 13,
              ),
              child: Text(widget.label),
            ),
          ),
        ),
      ),
    );
  }
}