import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_service.dart';
import '../models/member_model.dart';

final memberRepositoryProvider = Provider<MemberRepository>((ref) {
  return MemberRepository(ref.read(apiServiceProvider));
});

class MemberRepository {
  final ApiService _api;

  const MemberRepository(this._api);

  Future<List<MemberModel>> getMembers() async {
    final response = await _api.get(ApiConstants.members);
    final data = response.data;

    final List<dynamic> rawMembers;

    if (data is Map) {
      rawMembers = data['members'] is List ? data['members'] as List : const [];
    } else if (data is List) {
      rawMembers = data;
    } else {
      rawMembers = const [];
    }

    return rawMembers
        .whereType<Map>()
        .map((item) => MemberModel.fromJson(Map<String, dynamic>.from(item)))
        .where((member) => member.id != 0 && member.email.isNotEmpty)
        .toList();
  }

  Future<MemberModel> invite({
    required String email,
    required String role,
  }) async {
    final response = await _api.post(
      ApiConstants.members,
      body: {
        'email': email.trim().toLowerCase(),
        'role': role.trim().toLowerCase(),
      },
    );

    final data = Map<String, dynamic>.from(response.data as Map);

    return MemberModel.fromJson(
      Map<String, dynamic>.from(data['member'] as Map),
    );
  }

    Future<void> delete(int id) async {
      await _api.delete(ApiConstants.memberById(id));
    }
  }