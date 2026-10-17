import 'package:flutter/foundation.dart';

import '../models/api_exception.dart';
import '../models/lookup_option.dart';
import '../models/paged_result.dart';
import '../models/shift.dart';
import '../models/staff_member.dart';
import '../services/api_client.dart';

/// Osoblje je ograničen skup korisnika (par desetina) pa se učitava odjednom i filtrira
/// na klijentu - isti obrazac kao Stolovi/Zalihe. Smjene su vezane za sedmični raspon.
class StaffProvider extends ChangeNotifier {
  StaffProvider({required this.apiClient});

  final ApiClient apiClient;

  bool loading = false;
  String? error;
  List<StaffMember> staff = [];
  List<LookupOption> cities = [];

  Future<void> loadStaff() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final staffFuture = apiClient.getPaged(
        '/api/users',
        StaffMember.fromJson,
        query: {'staffOnly': true, 'pageSize': 100, 'sortBy': 'lastName'},
      );
      final citiesFuture = apiClient.getPaged('/api/cities', LookupOption.fromJson, query: {'pageSize': 100});
      final results = await Future.wait([staffFuture, citiesFuture]);
      staff = (results[0] as PagedResult<StaffMember>).items;
      cities = (results[1] as PagedResult<LookupOption>).items;
    } catch (e) {
      error = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju osoblja.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<int> createStaff({
    required String username,
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    String? phone,
    int? cityId,
    required String role,
    required String position,
    List<int>? imageBytes,
    String? imageFileName,
  }) async {
    final json = await apiClient.post('/api/users', body: {
      'username': username,
      'email': email,
      'password': password,
      'firstName': firstName,
      'lastName': lastName,
      'phone': phone,
      'cityId': cityId,
      'role': role,
      'position': position,
    }) as Map<String, dynamic>;
    final id = json['id'] as int;
    await _uploadImageAndReload(id, imageBytes, imageFileName);
    return id;
  }

  Future<void> updateStaff(
    int id, {
    required String firstName,
    required String lastName,
    String? phone,
    int? cityId,
    required String role,
    required bool isActive,
    required String position,
    List<int>? imageBytes,
    String? imageFileName,
  }) async {
    await apiClient.put('/api/users/$id', body: {
      'firstName': firstName,
      'lastName': lastName,
      'phone': phone,
      'cityId': cityId,
      'role': role,
      'isActive': isActive,
      'position': position,
    });
    await _uploadImageAndReload(id, imageBytes, imageFileName);
  }

  Future<void> deactivateStaff(int id) async {
    await apiClient.delete('/api/users/$id');
    await loadStaff();
  }

  /// Lista se osvjezava tek nakon uploada slike (i kad upload padne, jer je korisnik tada vec
  /// kreiran/izmijenjen) - inace bi lista zadrzala verziju zapisa bez slike.
  Future<void> _uploadImageAndReload(int id, List<int>? imageBytes, String? imageFileName) async {
    try {
      if (imageBytes != null && imageFileName != null) {
        await apiClient.postMultipart(
          '/api/users/$id/image',
          fileField: 'file',
          fileBytes: imageBytes,
          filename: imageFileName,
        );
      }
    } finally {
      await loadStaff();
    }
  }

  // --- Smjene ---
  DateTime weekStart = _mondayOf(DateTime.now());
  bool shiftsLoading = false;
  String? shiftsError;
  List<Shift> shifts = [];

  static DateTime _mondayOf(DateTime date) => DateTime(date.year, date.month, date.day).subtract(Duration(days: date.weekday - 1));

  Future<void> loadShifts() async {
    shiftsLoading = true;
    shiftsError = null;
    notifyListeners();
    try {
      final page = await apiClient.getPaged(
        '/api/shifts',
        Shift.fromJson,
        query: {
          'dateFrom': _dateOnly(weekStart),
          'dateTo': _dateOnly(weekStart.add(const Duration(days: 6))),
          'pageSize': 100,
        },
      );
      shifts = page.items;
    } catch (e) {
      shiftsError = e is ApiException ? e.message : 'Došlo je do greške pri učitavanju smjena.';
    } finally {
      shiftsLoading = false;
      notifyListeners();
    }
  }

  void setWeek(DateTime newWeekStart) {
    weekStart = _mondayOf(newWeekStart);
    loadShifts();
  }

  void goToPreviousWeek() => setWeek(weekStart.subtract(const Duration(days: 7)));

  void goToNextWeek() => setWeek(weekStart.add(const Duration(days: 7)));

  Future<void> createShift({
    required int userId,
    required DateTime date,
    required String startTime,
    required String endTime,
    String? note,
  }) async {
    await apiClient.post('/api/shifts', body: {
      'userId': userId,
      'date': _dateOnly(date),
      'startTime': startTime,
      'endTime': endTime,
      'note': note,
    });
    await loadShifts();
  }

  Future<void> updateShift(
    int id, {
    required int userId,
    required DateTime date,
    required String startTime,
    required String endTime,
    String? note,
  }) async {
    await apiClient.put('/api/shifts/$id', body: {
      'userId': userId,
      'date': _dateOnly(date),
      'startTime': startTime,
      'endTime': endTime,
      'note': note,
    });
    await loadShifts();
  }

  Future<void> deleteShift(int id) async {
    await apiClient.delete('/api/shifts/$id');
    await loadShifts();
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
