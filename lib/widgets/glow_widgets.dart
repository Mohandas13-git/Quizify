// lib/widgets/glow_widgets.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

// ─────────────────────────────────────────────
// GLOW CARD
// ─────────────────────────────────────────────
class GlowCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double? borderRadius;
  final List<BoxShadow>? shadows;
  final Gradient? gradient;
  final Color? borderColor;
  final double borderWidth;
  final double? width;
  final double? height;
  final VoidCallback? onTap;
  final bool enableBlur;

  const GlowCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius,
    this.shadows,
    this.gradient,
    this.borderColor,
    this.borderWidth = 1.0,
    this.width,
    this.height,
    this.onTap,
    this.enableBlur = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: gradient ?? AppColors.cardGradient,
          borderRadius: BorderRadius.circular(borderRadius ?? AppRadius.lg),
          border: Border.all(
            color: borderColor ?? AppColors.borderGlow,
            width: borderWidth,
          ),
          boxShadow: shadows ?? AppShadows.glowCard,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius ?? AppRadius.lg),
          child: enableBlur ? BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: _buildContent(),
          ) : _buildContent(),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Container(
      padding: padding ?? const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.05),
            Colors.white.withValues(alpha: 0.01),
          ],
        ),
      ),
      child: child,
    );
  }
}// ─────────────────────────────────────────────
// GLOW BUTTON
// ─────────────────────────────────────────────
class GlowButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool isLoading;
  final bool isOutlined;
  final double? width;
  final double height;
  final Gradient? gradient;
  final Color? textColor;
  final double fontSize;

  const GlowButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.isLoading = false,
    this.isOutlined = false,
    this.width,
    this.height = 52,
    this.gradient,
    this.textColor,
    this.fontSize = 15,
  });

  @override
  State<GlowButton> createState() => _GlowButtonState();
}

class _GlowButtonState extends State<GlowButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isOutlined) {
      return GestureDetector(
        onTapDown: (_) => _controller.forward(),
      onTapUp: (_) { 
        _controller.reverse(); 
        if (!widget.isLoading) widget.onTap?.call(); 
      },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnim,
        child: Container(
          width: widget.width ?? double.infinity,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.accentRoyal, width: 1.5),
            boxShadow: AppShadows.glowPurple,
          ),
          child: Center(
            child: widget.isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: AppColors.accentRoyal,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    widget.label,
                    style: GoogleFonts.poppins(
                      fontSize: widget.fontSize,
                      fontWeight: FontWeight.w600,
                      color: widget.textColor ?? AppColors.accentRoyal,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  return GestureDetector(
    onTapDown: (_) { if (!widget.isLoading) _controller.forward(); },
    onTapUp: (_) { 
      _controller.reverse(); 
      if (!widget.isLoading) widget.onTap?.call(); 
    },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnim,
        child: Container(
          width: widget.width ?? double.infinity,
          height: widget.height,
          decoration: BoxDecoration(
            gradient: widget.gradient ?? AppColors.primaryButtonGradient,
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: AppShadows.glowButton,
          ),
          child: Center(
            child: widget.isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(widget.icon, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        widget.label,
                        style: GoogleFonts.poppins(
                          fontSize: widget.fontSize,
                          fontWeight: FontWeight.w600,
                          color: widget.textColor ?? Colors.white,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// GLOW INPUT FIELD
// ─────────────────────────────────────────────
class GlowInput extends StatefulWidget {
  final String hint;
  final String? label;
  final IconData? prefixIcon;
  final IconData? suffixIcon;
  final bool obscure;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final VoidCallback? onSuffixTap;
  final int? maxLines;

  const GlowInput({
    super.key,
    required this.hint,
    this.label,
    this.prefixIcon,
    this.suffixIcon,
    this.obscure = false,
    this.controller,
    this.keyboardType,
    this.validator,
    this.onChanged,
    this.onSuffixTap,
    this.maxLines = 1,
  });

  @override
  State<GlowInput> createState() => _GlowInputState();
}

class _GlowInputState extends State<GlowInput> {
  bool _isFocused = false;
  bool _showPass = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(
            widget.label!,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
        ],
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: _isFocused ? AppShadows.glowInput : [],
          ),
          child: Focus(
            onFocusChange: (v) => setState(() => _isFocused = v),
            child: TextFormField(
              controller: widget.controller,
              obscureText: widget.obscure && !_showPass,
              enableSuggestions: !widget.obscure,
              autocorrect: !widget.obscure,
              keyboardType: widget.keyboardType,
              validator: widget.validator,
              onChanged: widget.onChanged,
              maxLines: widget.obscure ? 1 : widget.maxLines,
              style: GoogleFonts.poppins(
                color: AppColors.textPrimary,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: GoogleFonts.poppins(
                  color: AppColors.textMuted,
                  fontSize: 13,
                ),
                prefixIcon: widget.prefixIcon != null
                    ? Icon(
                        widget.prefixIcon,
                        color: _isFocused
                            ? AppColors.accentRoyal
                            : AppColors.textMuted,
                        size: 18,
                      )
                    : null,
                suffixIcon: widget.obscure
                    ? GestureDetector(
                        onTap: () =>
                            setState(() => _showPass = !_showPass),
                        child: Icon(
                          _showPass
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.textMuted,
                          size: 18,
                        ),
                      )
                    : widget.suffixIcon != null
                        ? GestureDetector(
                            onTap: widget.onSuffixTap,
                            child: Icon(
                              widget.suffixIcon,
                              color: AppColors.textMuted,
                              size: 18,
                            ),
                          )
                        : null,
                filled: true,
                fillColor: AppColors.bgCardLight.withValues(alpha: 0.7),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  borderSide: const BorderSide(
                    color: AppColors.borderSubtle,
                    width: 1,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  borderSide: const BorderSide(
                    color: AppColors.accentRoyal,
                    width: 1.5,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  borderSide: const BorderSide(
                    color: AppColors.error,
                    width: 1,
                  ),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  borderSide: const BorderSide(
                    color: AppColors.error,
                    width: 1.5,
                  ),
                ),
                errorStyle: GoogleFonts.poppins(
                  color: AppColors.error,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// APP LOGO
// ─────────────────────────────────────────────
class AppLogo extends StatelessWidget {
  final double size;
  final bool showText;
  final bool showTagline;

  const AppLogo({
    super.key,
    this.size = 56,
    this.showText = true,
    this.showTagline = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.accentBlue, AppColors.primaryBlue],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.accentBlue.withValues(alpha: 0.5),
                blurRadius: 20,
                spreadRadius: 2,
              ),
              BoxShadow(
                color: AppColors.neonBlue.withValues(alpha: 0.3),
                blurRadius: 40,
                spreadRadius: -5,
              ),
            ],
          ),
          child: Center(
            child: CustomPaint(
              size: Size(size * 0.6, size * 0.6),
              painter: LogoPainter(),
            ),
          ),
        ),
        if (showText) ...[
          const SizedBox(height: 10),
          ShaderMask(
            shaderCallback: (bounds) =>
                AppColors.accentGradient.createShader(bounds),
            child: Text(
              'QUIZIFY',
              style: GoogleFonts.poppins(
                fontSize: size * 0.42,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 3,
              ),
            ),
          ),
        ],
        if (showTagline) ...[
          const SizedBox(height: 4),
          Text(
            'Secure. Smart. Seamless.',
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: AppColors.textSecondary,
              letterSpacing: 1,
            ),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────
// STAT CARD (dashboard metric tile)
// ─────────────────────────────────────────────
class StatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color? accentColor;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
    this.accentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? AppColors.accentRoyal;
    return GlowCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      borderColor: color.withValues(alpha: 0.3),
      shadows: [
        BoxShadow(color: color.withValues(alpha: 0.15), blurRadius: 20, spreadRadius: 0),
        BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 10),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// SCREEN BACKGROUND SCAFFOLD
// ─────────────────────────────────────────────
class GlowScaffold extends StatelessWidget {
  final Widget child;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  const GlowScaffold({
    super.key,
    required this.child,
    this.appBar,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDeepBlack,
      appBar: appBar,
      bottomNavigationBar: bottomNavigationBar,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppColors.backgroundGradient,
        ),
        child: Stack(
          children: [
            // Background orb blobs
            Positioned(
              top: -100,
              right: -80,
              child: _GlowOrb(
                color: AppColors.accentBlue.withValues(alpha: 0.12),
                size: 280,
              ),
            ),
            Positioned(
              bottom: -60,
              left: -80,
              child: _GlowOrb(
                color: AppColors.neonBlue.withValues(alpha: 0.08),
                size: 240,
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final Color color;
  final double size;
  const _GlowOrb({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, Colors.transparent],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// SECTION HEADER
// ─────────────────────────────────────────────
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        if (actionLabel != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionLabel!,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.accentRoyal,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// DIVIDER WITH TEXT
// ─────────────────────────────────────────────
class TextDivider extends StatelessWidget {
  final String text;
  const TextDivider({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.borderSubtle, thickness: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textMuted,
            ),
          ),
        ),
        const Expanded(child: Divider(color: AppColors.borderSubtle, thickness: 1)),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// GLOW BADGE
// ─────────────────────────────────────────────
class GlowBadge extends StatelessWidget {
  final String label;
  final Color? color;
  const GlowBadge({super.key, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: c.withValues(alpha: 0.4), width: 1),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: c,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────

class LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 300.0;
    
    final paintWhite = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10 * scale;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2.5;

    // Outer Circle (Stopwatch body)
    canvas.drawCircle(center, radius, paintWhite);

    // Top Button
    final topRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy - radius - 20 * scale),
      width: 40 * scale,
      height: 50 * scale,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(topRect, Radius.circular(10 * scale)),
      Paint()..color = Colors.white,
    );

    // Side Button
    final sideRect = Rect.fromCenter(
      center: Offset(center.dx + radius - 10 * scale, center.dy - radius / 2),
      width: 50 * scale,
      height: 30 * scale,
    );
    canvas.save();
    canvas.translate(sideRect.center.dx, sideRect.center.dy);
    canvas.rotate(0.7);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 50 * scale, height: 30 * scale),
        Radius.circular(8 * scale),
      ),
      Paint()..color = Colors.white,
    );
    canvas.restore();

    // Inner Clock Circle
    final innerRadius = radius * 0.6;
    canvas.drawCircle(center, innerRadius, paintWhite..strokeWidth = 6 * scale);

    // Clock Hand
    final handPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 6 * scale
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      center,
      Offset(center.dx, center.dy + innerRadius * 0.5),
      handPaint,
    );

    // Curved Arrow
    final path = Path();
    path.addArc(
      Rect.fromCircle(center: center, radius: innerRadius * 0.9),
      2.5,
      3.5,
    );
    canvas.drawPath(path, paintWhite..strokeWidth = 6 * scale);

    // Arrow head
    final arrowPath = Path();
    arrowPath.moveTo(center.dx - innerRadius * 0.8, center.dy);
    arrowPath.lineTo(center.dx - innerRadius * 0.9, center.dy - 10 * scale);
    arrowPath.lineTo(center.dx - innerRadius * 0.7, center.dy - 10 * scale);
    arrowPath.close();
    canvas.drawPath(arrowPath, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
