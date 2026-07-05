// lib/screens/student/notifications_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glow_widgets.dart';
import '../../models/app_models.dart';
import '../../services/app_state.dart';
import '../../services/app_exceptions.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final uid  = context.read<AppState>().currentUser?.id;
      if (uid == null) { setState(() => _loading = false); return; }
      final data = await context.read<AppState>()
          .notificationService.getNotifications(uid);
      if (mounted) setState(() { _items = data; _loading = false; });
    } on AppException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _markAllRead() async {
    try {
      final uid = context.read<AppState>().currentUser?.id;
      if (uid == null) return;
      await context.read<AppState>().notificationService.markAllRead(uid);
      if (mounted) {
        setState(() {
          _items = _items.map((n) => AppNotification(
            id: n.id, userId: n.userId, title: n.title, body: n.body,
            type: n.type, isRead: true, createdAt: n.createdAt, metadata: n.metadata,
          )).toList();
        });
      }
    } catch (_) {}
  }

  int get _unread => _items.where((n) => !n.isRead).length;

  @override
  Widget build(BuildContext context) {
    return GlowScaffold(
      child: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(children: [
                GestureDetector(
                  onTap: () => Navigator.maybePop(context),
                  child: Container(
                    width: 38, height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.bgCardLight.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: const Icon(Icons.arrow_back_ios_new,
                        color: AppColors.textSecondary, size: 16),
                  ),
                ),
                const SizedBox(width: 12),
                Text('Notifications', style: GoogleFonts.poppins(
                    fontSize: 20, fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
                const Spacer(),
                if (_unread > 0)
                  GestureDetector(
                    onTap: _markAllRead,
                    child: Text('Mark all read', style: GoogleFonts.poppins(
                        fontSize: 12, color: AppColors.accentRoyal,
                        fontWeight: FontWeight.w500)),
                  ),
              ]).animate().fadeIn(duration: 400.ms),
            ),

            // Unread count pill
            if (_unread > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.accentBlue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(color: AppColors.accentBlue.withValues(alpha: 0.3)),
                    ),
                    child: Text('$_unread unread', style: GoogleFonts.poppins(
                        fontSize: 11, color: AppColors.accentRoyal, fontWeight: FontWeight.w600)),
                  ).animate(delay: 100.ms).fadeIn(),
                ),
              ),
            if (_unread > 0) const SizedBox(height: AppSpacing.sm),

            // List
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.accentRoyal))
                  : _error != null
                      ? Center(child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            const Icon(Icons.error_outline, color: AppColors.error, size: 48),
                            const SizedBox(height: 16),
                            Text(_error!, textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                    fontSize: 13, color: AppColors.textSecondary)),
                            const SizedBox(height: 16),
                            GlowButton(label: 'Retry', isOutlined: true,
                                onTap: _load, width: 120, height: 42),
                          ]),
                        ))
                      : _items.isEmpty
                          ? Center(child: Column(
                              mainAxisAlignment: MainAxisAlignment.center, children: [
                              const Icon(Icons.notifications_none_outlined,
                                  color: AppColors.textMuted, size: 64),
                              const SizedBox(height: 16),
                              Text('No notifications yet.',
                                  style: GoogleFonts.poppins(
                                      fontSize: 14, color: AppColors.textSecondary)),
                            ]))
                          : RefreshIndicator(
                              color: AppColors.accentRoyal,
                              backgroundColor: AppColors.bgCard,
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                itemCount: _items.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 6),
                                itemBuilder: (_, i) {
                                  final n = _items[i];
                                  return _NotifTile(notif: n)
                                      .animate(delay: Duration(milliseconds: 50 * i))
                                      .fadeIn().slideX(begin: 0.05, end: 0);
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotifTile extends StatelessWidget {
  final AppNotification notif;
  const _NotifTile({required this.notif});

  IconData get _icon => switch (notif.type) {
    'exam_scheduled'   => Icons.assignment_outlined,
    'result_published' => Icons.bar_chart_outlined,
    _                  => Icons.notifications_outlined,
  };

  Color get _color => switch (notif.type) {
    'exam_scheduled'   => AppColors.accentRoyal,
    'result_published' => AppColors.success,
    _                  => AppColors.info,
  };

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60)  return 'Just now';
    if (diff.inMinutes < 60)  return '${diff.inMinutes}m ago';
    if (diff.inHours < 24)    return '${diff.inHours}h ago';
    if (diff.inDays < 7)      return '${diff.inDays}d ago';
    const m = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${m[dt.month-1]} ${dt.day}';
  }

  @override
  Widget build(BuildContext context) {
    return GlowCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: notif.isRead ? AppColors.borderGlow : _color.withValues(alpha: 0.35),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: _color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: _color.withValues(alpha: 0.3)),
          ),
          child: Icon(_icon, color: _color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(notif.title, style: GoogleFonts.poppins(
                fontSize: 13, fontWeight: notif.isRead ? FontWeight.w500 : FontWeight.w700,
                color: AppColors.textPrimary))),
            if (!notif.isRead)
              Container(width: 8, height: 8,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _color,
                      boxShadow: [BoxShadow(color: _color.withValues(alpha: 0.5), blurRadius: 6)])),
          ]),
          const SizedBox(height: 3),
          Text(notif.body, style: GoogleFonts.poppins(
              fontSize: 12, color: AppColors.textSecondary, height: 1.4)),
          const SizedBox(height: 5),
          Text(_timeAgo(notif.createdAt), style: GoogleFonts.poppins(
              fontSize: 10, color: AppColors.textMuted)),
        ])),
      ]),
    );
  }
}
