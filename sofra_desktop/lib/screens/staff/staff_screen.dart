import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/shift.dart';
import '../../models/staff_member.dart';
import '../../providers/staff_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_view.dart';
import '../../widgets/error_view.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/loading_view.dart';
import 'widgets/shift_form_dialog.dart';
import 'widgets/staff_form_dialog.dart';

enum _StaffTab { employees, shifts }

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  _StaffTab _tab = _StaffTab.employees;
  final _searchController = TextEditingController();
  String? _roleFilter;
  bool? _isActiveFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<StaffProvider>().loadStaff();
      context.read<StaffProvider>().loadShifts();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<StaffProvider>();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _TabButton(
                label: 'Zaposlenici (${staff.staff.length})',
                selected: _tab == _StaffTab.employees,
                onTap: () => setState(() => _tab = _StaffTab.employees),
              ),
              const SizedBox(width: 8),
              _TabButton(
                label: 'Smjene',
                selected: _tab == _StaffTab.shifts,
                onTap: () => setState(() => _tab = _StaffTab.shifts),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _tab == _StaffTab.employees
                ? _EmployeesTab(
                    staff: staff,
                    searchController: _searchController,
                    roleFilter: _roleFilter,
                    isActiveFilter: _isActiveFilter,
                    onRoleChanged: (value) => setState(() => _roleFilter = value),
                    onActiveChanged: (value) => setState(() => _isActiveFilter = value),
                    onSearchChanged: () => setState(() {}),
                  )
                : const _ShiftsTab(),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.dark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmployeesTab extends StatelessWidget {
  const _EmployeesTab({
    required this.staff,
    required this.searchController,
    required this.roleFilter,
    required this.isActiveFilter,
    required this.onRoleChanged,
    required this.onActiveChanged,
    required this.onSearchChanged,
  });

  final StaffProvider staff;
  final TextEditingController searchController;
  final String? roleFilter;
  final bool? isActiveFilter;
  final ValueChanged<String?> onRoleChanged;
  final ValueChanged<bool?> onActiveChanged;
  final VoidCallback onSearchChanged;

  @override
  Widget build(BuildContext context) {
    if (staff.loading && staff.staff.isEmpty) {
      return const LoadingView(message: 'Učitavanje osoblja...');
    }
    if (staff.error != null) {
      return ErrorView(message: staff.error!, onRetry: () => staff.loadStaff());
    }

    final search = searchController.text.trim().toLowerCase();
    final filtered = staff.staff.where((member) {
      if (search.isNotEmpty && !member.fullName.toLowerCase().contains(search) && !member.email.toLowerCase().contains(search)) {
        return false;
      }
      if (roleFilter != null && member.role != roleFilter) return false;
      if (isActiveFilter != null && member.isActive != isActiveFilter) return false;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilterBar(
          searchHint: 'Pretraži osoblje...',
          searchController: searchController,
          onSearchChanged: (_) => onSearchChanged(),
          extraFilters: [
            SizedBox(
              width: 150,
              child: DropdownButtonFormField<String?>(
                initialValue: roleFilter,
                isDense: true,
                decoration: const InputDecoration(labelText: 'Uloga'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Sve')),
                  DropdownMenuItem(value: 'Admin', child: Text('Admin')),
                  DropdownMenuItem(value: 'Konobar', child: Text('Konobar')),
                  DropdownMenuItem(value: 'Kuhar', child: Text('Kuhar')),
                ],
                onChanged: onRoleChanged,
              ),
            ),
            SizedBox(
              width: 150,
              child: DropdownButtonFormField<bool?>(
                initialValue: isActiveFilter,
                isDense: true,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Svi')),
                  DropdownMenuItem(value: true, child: Text('Aktivan')),
                  DropdownMenuItem(value: false, child: Text('Neaktivan')),
                ],
                onChanged: onActiveChanged,
              ),
            ),
          ],
          trailing: FilledButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Novi zaposlenik'),
            onPressed: () => showDialog<void>(context: context, builder: (_) => const StaffFormDialog()),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyView(message: 'Nema zaposlenika za odabrane filtere.', icon: Icons.people_outline)
              : _EmployeesTable(members: filtered),
        ),
      ],
    );
  }
}

class _EmployeesTable extends StatelessWidget {
  const _EmployeesTable({required this.members});

  final List<StaffMember> members;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Zaposlenik', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Uloga', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Pozicija', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('E-mail', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.w600))),
            DataColumn(label: Text('Akcije', style: TextStyle(fontWeight: FontWeight.w600))),
          ],
          rows: [for (final member in members) _buildRow(context, member)],
        ),
      ),
    );
  }

  DataRow _buildRow(BuildContext context, StaffMember member) {
    return DataRow(cells: [
      DataCell(Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 16, child: Text(_initials(member.fullName), style: const TextStyle(fontSize: 12))),
          const SizedBox(width: 10),
          Text(member.fullName),
        ],
      )),
      DataCell(Text(member.role)),
      DataCell(Text(member.position ?? '—')),
      DataCell(Text(member.email)),
      DataCell(_StatusPill(isActive: member.isActive)),
      DataCell(Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 20),
            tooltip: 'Uredi',
            onPressed: () => showDialog<void>(context: context, builder: (_) => StaffFormDialog(existing: member)),
          ),
          if (member.isActive)
            IconButton(
              icon: const Icon(Icons.block, size: 20, color: AppColors.danger),
              tooltip: 'Deaktiviraj',
              onPressed: () => _deactivate(context, member),
            ),
        ],
      )),
    ]);
  }

  Future<void> _deactivate(BuildContext context, StaffMember member) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Deaktivacija zaposlenika',
      message: 'Deaktivirati zaposlenika "${member.fullName}"? Neće se moći prijaviti dok se ponovo ne aktivira.',
      confirmLabel: 'Deaktiviraj',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    final staffProvider = context.read<StaffProvider>();
    try {
      await staffProvider.deactivateStaff(member.id);
      if (context.mounted) showAppToast(context, 'Zaposlenik "${member.fullName}" je deaktiviran.');
    } catch (e) {
      if (context.mounted) showAppToast(context, e.toString(), isError: true);
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.success : AppColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(isActive ? 'Aktivan' : 'Neaktivan', style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class _ShiftsTab extends StatelessWidget {
  const _ShiftsTab();

  @override
  Widget build(BuildContext context) {
    final staff = context.watch<StaffProvider>();

    if (staff.shiftsLoading && staff.shifts.isEmpty && staff.staff.isEmpty) {
      return const LoadingView(message: 'Učitavanje smjena...');
    }
    if (staff.shiftsError != null) {
      return ErrorView(message: staff.shiftsError!, onRetry: () => staff.loadShifts());
    }

    final weekEnd = staff.weekStart.add(const Duration(days: 6));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(icon: const Icon(Icons.chevron_left), onPressed: staff.goToPreviousWeek),
            Text(
              'Raspored smjena · ${formatDate(staff.weekStart)} - ${formatDate(weekEnd)}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            IconButton(icon: const Icon(Icons.chevron_right), onPressed: staff.goToNextWeek),
            const Spacer(),
            FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Dodaj smjenu'),
              onPressed: () => showShiftFormDialog(context, initialDate: staff.weekStart),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: staff.staff.isEmpty
              ? const EmptyView(message: 'Nema zaposlenika za raspored.', icon: Icons.calendar_month_outlined)
              : _ShiftGrid(weekStart: staff.weekStart, staffList: staff.staff, shifts: staff.shifts),
        ),
      ],
    );
  }
}

class _ShiftGrid extends StatelessWidget {
  const _ShiftGrid({required this.weekStart, required this.staffList, required this.shifts});

  final DateTime weekStart;
  final List<StaffMember> staffList;
  final List<Shift> shifts;

  static const _dayLabels = ['PON', 'UTO', 'SRI', 'ČET', 'PET', 'SUB', 'NED'];

  @override
  Widget build(BuildContext context) {
    final activeStaff = staffList.where((s) => s.isActive).toList();
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [
            const DataColumn(label: Text('Zaposlenik', style: TextStyle(fontWeight: FontWeight.w600))),
            for (var i = 0; i < 7; i++)
              DataColumn(
                label: Text(
                  '${_dayLabels[i]} ${formatDate(weekStart.add(Duration(days: i))).substring(0, 5)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
          ],
          rows: [for (final member in activeStaff) _buildRow(context, member)],
        ),
      ),
    );
  }

  DataRow _buildRow(BuildContext context, StaffMember member) {
    return DataRow(cells: [
      DataCell(Text(member.fullName)),
      for (var i = 0; i < 7; i++) DataCell(_DayCell(day: weekStart.add(Duration(days: i)), userId: member.id, shifts: shifts)),
    ]);
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.userId, required this.shifts});

  final DateTime day;
  final int userId;
  final List<Shift> shifts;

  @override
  Widget build(BuildContext context) {
    final dayShifts = shifts.where((s) => s.userId == userId && _isSameDate(s.date, day)).toList();

    if (dayShifts.isEmpty) {
      return IconButton(
        icon: const Icon(Icons.add, size: 16, color: Colors.black26),
        tooltip: 'Dodaj smjenu',
        onPressed: () => showShiftFormDialog(context, initialUserId: userId, initialDate: day),
      );
    }

    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final shift in dayShifts)
          InputChip(
            label: Text('${formatTimeOfDay(shift.startTime)}-${formatTimeOfDay(shift.endTime)}'),
            onPressed: () => showShiftFormDialog(context, existing: shift),
            onDeleted: () => _delete(context, shift),
          ),
      ],
    );
  }

  bool _isSameDate(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _delete(BuildContext context, Shift shift) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje smjene',
      message: 'Obrisati smjenu ${formatTimeOfDay(shift.startTime)}-${formatTimeOfDay(shift.endTime)} za ${shift.userName}?',
      confirmLabel: 'Obriši',
      danger: true,
    );
    if (!confirmed || !context.mounted) return;
    final staffProvider = context.read<StaffProvider>();
    try {
      await staffProvider.deleteShift(shift.id);
      if (context.mounted) showAppToast(context, 'Smjena je obrisana.');
    } catch (e) {
      if (context.mounted) showAppToast(context, e.toString(), isError: true);
    }
  }
}
