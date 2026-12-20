import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

/// Browser requests carry Clerk's session cookie. Credentials must be
/// included explicitly because the default web client omits them.
http.Client createAuthHttpClient() {
  final client = BrowserClient()..withCredentials = true;
  return client;
}
