import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/app_popup.dart';
import '../../data/models/member_model.dart';
import '../../data/repositories/member_repository.dart';
import '../../features/auth/controllers/auth_controller.dart';

final membersProvider = FutureProvider.autoDispose<List<MemberModel>>((ref) async {
  final session = ref.watch(authControllerProvider).valueOrNull;
  final user = session?.user;

  if (user == null) {
    return <MemberModel>[];
  }

  if (user.role?.toLowerCase().trim() != 'owner') {
    return <MemberModel>[];
  }

  if (user.business == null) {
    return <MemberModel>[];
  }

  return ref.read(memberRepositoryProvider).getMembers();
});

class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersState = ref.watch(membersProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFF),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(membersProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Anggota',
                      style: TextStyle(
                        color: AppColors.darkText,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.blue.withValues(alpha: 0.20),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _showInviteDialog(context, ref),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_rounded, color: Colors.white, size: 20),
                              SizedBox(width: 6),
                              Text(
                                'Tambah Staf',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFDCEEFF)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.blue.withValues(alpha: 0.08),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: membersState.when(
                  data: (members) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MemberGroup(
                        title: 'Sekretaris',
                        role: 'sekretaris',
                        color: AppColors.blue,
                        members: members.where((e) => e.isSekretaris).toList(),
                        onDelete: (member) => _deleteMember(context, ref, member),
                      ),
                      const SizedBox(height: 18),
                      _MemberGroup(
                        title: 'Bendahara',
                        role: 'bendahara',
                        color: AppColors.success,
                        members: members.where((e) => e.isBendahara).toList(),
                        onDelete: (member) => _deleteMember(context, ref, member),
                      ),
                    ],
                  ),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 80),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (error, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      error.toString(),
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showInviteDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _InviteMemberDialog(ref: ref),
    );
  }

  Future<void> _deleteMember(
    BuildContext context,
    WidgetRef ref,
    MemberModel member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Anggota'),
        content: Text('Hapus ${member.email} dari daftar anggota?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref.read(memberRepositoryProvider).delete(member.id);
      ref.invalidate(membersProvider);

      if (!context.mounted) return;
      await AppPopup.success(
        context,
        title: 'Berhasil',
        message: 'Anggota berhasil dihapus.',
      );
    } catch (e) {
      if (!context.mounted) return;
      await AppPopup.error(
        context,
        title: 'Gagal Menghapus',
        message: e.toString(),
      );
    }
  }
}

class _MemberGroup extends StatelessWidget {
  final String title;
  final String role;
  final Color color;
  final List<MemberModel> members;
  final ValueChanged<MemberModel> onDelete;

  const _MemberGroup({
    required this.title,
    required this.role,
    required this.color,
    required this.members,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFDCEEFF)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: const Color(0xFFEAF6FF),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.darkText,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            if (members.isEmpty)
              Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  'Belum ada anggota ${title.toLowerCase()}.',
                  style: const TextStyle(
                    color: AppColors.softText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else
              ...members.map(
                (member) => Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: _MemberTile(
                    member: member,
                    color: color,
                    onDelete: () => onDelete(member),
                  ),
                ),
              ),
            if (members.isNotEmpty) const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  final MemberModel member;
  final Color color;
  final VoidCallback onDelete;

  const _MemberTile({
    required this.member,
    required this.color,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor =
        member.isAccepted ? AppColors.success : AppColors.warning;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCEEFF)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.groups_2_rounded,
              color: color,
              size: 22,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  member.statusLabel,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          IconButton(
            onPressed: onDelete,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.danger,
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteMemberDialog extends ConsumerStatefulWidget {
  final WidgetRef ref;

  const _InviteMemberDialog({required this.ref});

  @override
  ConsumerState<_InviteMemberDialog> createState() => _InviteMemberDialogState();
}

class _InviteMemberDialogState extends ConsumerState<_InviteMemberDialog> {
  final _emailController = TextEditingController();
  String? _role;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    String cleanErrorMessage(Object error) {
      final raw = error.toString();

      return raw
          .replaceAll('Exception:', '')
          .replaceAll('AppException:', '')
          .replaceAll('ValidationException:', '')
          .replaceAll('ForbiddenException:', '')
          .replaceAll('UnauthorizedException:', '')
          .trim();
    }
    final email = _emailController.text.trim().toLowerCase();

    if (email.isEmpty || !email.contains('@')) {
      await AppPopup.warning(
        context,
        title: 'Email Tidak Valid',
        message: 'Masukkan akun Gmail anggota dengan benar.',
      );
      return;
    }

    if (_role == null || _role!.isEmpty) {
      await AppPopup.warning(
        context,
        title: 'Kategori Kosong',
        message: 'Pilih kategori anggota terlebih dahulu.',
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await widget.ref.read(memberRepositoryProvider).invite(
            email: email,
            role: _role!,
          );

      widget.ref.invalidate(membersProvider);

      if (!mounted) return;

      Navigator.pop(context);

      await AppPopup.success(
        context,
        title: 'Undangan Dikirim',
        message: 'Anggota berhasil ditambahkan dan menunggu undangan diterima.',
      );
    } catch (e) {
      widget.ref.invalidate(membersProvider);

      if (!mounted) return;

      await AppPopup.error(
        context,
        title: 'Gagal Mengundang',
        message: cleanErrorMessage(e),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tambah Anggota Staf',
                      style: TextStyle(
                        color: AppColors.darkText,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Gmail Anggota',
                style: TextStyle(
                  color: AppColors.darkText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                enabled: !_isLoading,
                decoration: _inputDecoration('Masukkan akun gmail'),
              ),
              const SizedBox(height: 16),
              const Text(
                'Kategori Anggota',
                style: TextStyle(
                  color: AppColors.darkText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: _inputDecoration('Pilih kategori'),
                items: const [
                  DropdownMenuItem(value: 'sekretaris', child: Text('Sekretaris')),
                  DropdownMenuItem(value: 'bendahara', child: Text('Bendahara')),
                ],
                onChanged: _isLoading ? null : (value) => setState(() => _role = value),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isLoading ? null : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Undang Anggota',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.softText, fontSize: 13),
      filled: true,
      fillColor: const Color(0xFFF4F8FB),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.blue, width: 1.2),
      ),
    );
  }
}
