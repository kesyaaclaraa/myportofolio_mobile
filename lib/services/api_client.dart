import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:myportofolio_mobile/config.dart';
import 'package:myportofolio_mobile/models/education.dart';
import 'package:myportofolio_mobile/models/project.dart';

/// Exception thrown when an API request returns a non-2xx status code.
class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// HTTP client for the MyPortfolio Django REST Framework backend.
class ApiClient {
  ApiClient({http.Client? client, this.baseUrl = apiBaseUrl})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  static const _jsonHeaders = {
    'Accept': 'application/json',
    'Content-Type': 'application/json; charset=UTF-8',
  };

  Map<String, String> _authHeaders(String token) => {
    ..._jsonHeaders,
    'Authorization': 'Token $token',
  };

  Future<List<T>> _getList<T>(
    String path,
    T Function(Map<String, dynamic> json) fromJson,
  ) async {
    final response = await _client.get(
      _uri(path),
      headers: const {'Accept': 'application/json'},
    );
    _ensureSuccess(response);

    final decoded = jsonDecode(response.body) as List<dynamic>;
    return decoded
        .map((item) => fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<T> _post<T>(
    String path,
    Map<String, dynamic> body,
    T Function(Map<String, dynamic> json) fromJson, {
    required String token,
  }) async {
    final response = await _client.post(
      _uri(path),
      headers: _authHeaders(token),
      body: jsonEncode(body),
    );
    _ensureSuccess(response);

    return fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  // ---------- Projects ----------

  Future<List<Project>> getProjects() =>
      _getList('/api/v1/projects/', Project.fromJson);

  Future<Project> createProject(Project project, {required String token}) =>
      _post(
        '/api/v1/projects/',
        project.toJson(),
        Project.fromJson,
        token: token,
      );

  // ---------- Education ----------

  /// Public: anyone can read the education history.
  Future<List<Education>> getEducations() =>
      _getList('/api/v1/education/', Education.fromJson);

  /// Requires the portfolio owner's token.
  Future<Education> createEducation(
    Education education, {
    required String token,
  }) => _post(
    '/api/v1/education/',
    education.toJson(),
    Education.fromJson,
    token: token,
  );

  /// Requires the portfolio owner's token.
  Future<void> deleteEducation(String id, {required String token}) async {
    final response = await _client.delete(
      _uri('/api/v1/education/$id/'),
      headers: _authHeaders(token),
    );
    _ensureSuccess(response);
  }

  // ---------- Auth ----------

  Future<String> obtainToken(String username, String password) async {
    final response = await _client.post(
      _uri('/api/v1/auth/token/'),
      headers: _jsonHeaders,
      body: jsonEncode({'username': username, 'password': password}),
    );
    _ensureSuccess(response);

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return decoded['token'] as String;
  }

  Future<void> logout({required String token}) async {
    final response = await _client.post(
      _uri('/api/v1/auth/logout/'),
      headers: {'Accept': 'application/json', 'Authorization': 'Token $token'},
    );
    _ensureSuccess(response);
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw ApiException(response.statusCode, response.body);
  }
}
