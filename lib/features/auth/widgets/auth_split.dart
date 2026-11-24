import 'package:flutter/material.dart';

import '../../../core/widgets/builza_mark.dart';

class AuthSplit extends StatelessWidget {
  const AuthSplit({super.key, required this.child, this.showMobileBrand = true});

  final Widget child;
  final bool showMobileBrand;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 980;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: wide
          ? Row(
              children: [
                const Expanded(flex: 5, child: _BrandPane()),
                Expanded(flex: 6, child: _FormPane(child: child)),
              ],
            )
          : _FormPane(child: child, showMobileBrand: showMobileBrand),
    );
  }
}

class _FormPane extends StatelessWidget {
  const _FormPane({required this.child, this.showMobileBrand = false});

  final Widget child;
  final bool showMobileBrand;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(28, 36, 28, 36),
            children: [
              if (showMobileBrand) ...[
                const BuilzaLogo(height: 48),
                const SizedBox(height: 28),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandPane extends StatelessWidget {
  const _BrandPane();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1C8DE6), Color(0xFF123A73), Color(0xFF0B274C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -60,
            left: -40,
            child: _Blob(size: 220, color: Colors.white.withValues(alpha: 0.06)),
          ),
          Positioned(
            bottom: 80,
            right: -30,
            child: _Blob(size: 180, color: Colors.white.withValues(alpha: 0.05)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 48),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: double.infinity,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const BuilzaLogo(height: 160),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
