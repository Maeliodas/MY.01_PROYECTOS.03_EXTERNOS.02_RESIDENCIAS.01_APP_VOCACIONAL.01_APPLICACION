import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../constants/app_constants.dart';

class DashboardApi {
  DashboardApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (AppConstants.apiKey.isNotEmpty)
          'Authorization': 'Bearer ${AppConstants.apiKey}',
      };

  Future<bool> sendEvaluation(Map<String, dynamic> payload) async {
    try {
      final response = await _client
          .post(
            Uri.parse('${AppConstants.apiBaseUrl}/evaluations'),
            headers: _headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint('DashboardApi.sendEvaluation: HTTP ${response.statusCode}');
        return false;
      }
      return true;
    } catch (error) {
      debugPrint('DashboardApi.sendEvaluation: $error');
      return false;
    }
  }

  Future<Map<String, dynamic>?> fetchCatalogSnapshot() async {
    try {
      final response = await _client
          .get(
            Uri.parse('${AppConstants.apiBaseUrl}/catalogs'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
            'DashboardApi.fetchCatalogSnapshot: HTTP ${response.statusCode}');
        return null;
      }
      final decoded = jsonDecode(response.body);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (error) {
      debugPrint('DashboardApi.fetchCatalogSnapshot: $error');
      return null;
    }
  }

  /// Versión ligera del catálogo (pocos bytes). Null si no hay red o el
  /// panel aún no expone el endpoint (paneles viejos).
  Future<int?> fetchCatalogVersion() async {
    try {
      final response = await _client
          .get(
            Uri.parse('${AppConstants.apiBaseUrl}/catalog-version'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
            'DashboardApi.fetchCatalogVersion: HTTP ${response.statusCode}');
        return null;
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return null;
      final version = decoded['version'];
      return version is num ? version.toInt() : int.tryParse('$version');
    } catch (error) {
      debugPrint('DashboardApi.fetchCatalogVersion: $error');
      return null;
    }
  }

  /// Estado de una sugerencia en el panel:
  /// `{status: pending|rejected|approved, suggestion_id, school_id?}` o
  /// `{status: null}` si nunca se sugirió. Devuelve null si no hay red o el
  /// panel no expone el endpoint (paneles viejos): en ese caso no se debe
  /// limpiar nada local, se reintenta en el siguiente envío.
  Future<Map<String, dynamic>?> fetchSuggestionStatus({
    required String kind,
    required String name,
    String? variant,
    String? municipalityId,
    String? stateId,
  }) async {
    try {
      final uri =
          Uri.parse('${AppConstants.apiBaseUrl}/suggestion-status').replace(
        queryParameters: {
          'kind': kind,
          'name': name,
          if (variant != null && variant.isNotEmpty) 'variant': variant,
          if (municipalityId != null && municipalityId.isNotEmpty)
            'municipality_id': municipalityId,
          if (stateId != null && stateId.isNotEmpty) 'state_id': stateId,
        },
      );
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
            'DashboardApi.fetchSuggestionStatus: HTTP ${response.statusCode}');
        return null;
      }
      final decoded = jsonDecode(response.body);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (error) {
      debugPrint('DashboardApi.fetchSuggestionStatus: $error');
      return null;
    }
  }

  Future<bool> sendCatalogSuggestion({
    required String kind,
    required String name,
    String? municipalityId,
    String? variant,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('${AppConstants.apiBaseUrl}/catalog-suggestions'),
            headers: _headers,
            body: jsonEncode({
              'kind': kind,
              'name': name,
              if (municipalityId != null) 'municipality_id': municipalityId,
              if (variant != null && variant.trim().isNotEmpty)
                'variant': variant.trim()
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
            'DashboardApi.sendCatalogSuggestion: HTTP ${response.statusCode}');
        return false;
      }
      return true;
    } catch (error) {
      debugPrint('DashboardApi.sendCatalogSuggestion: $error');
      return false;
    }
  }
}
