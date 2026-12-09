import 'package:http/http.dart' as http;

/// Native HTTP client. Session credentials are sent explicitly by the SDK.
http.Client createAuthHttpClient() => http.Client();
