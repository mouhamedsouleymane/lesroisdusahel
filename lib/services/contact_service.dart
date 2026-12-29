import 'package:url_launcher/url_launcher.dart';
import '../config/api_config.dart';

class ContactService {
  static const String schoolPhone = '+22790001122';
  static String get schoolWebsite => ApiConfig.productionUrl;

  /// Passer un appel téléphonique au secrétariat
  static Future<bool> callSchool() async {
    final url = Uri.parse('tel:$schoolPhone');
    if (await canLaunchUrl(url)) {
      return await launchUrl(url);
    }
    return false;
  }

  /// Ouvrir le portail web de l'école ou un document PDF officiel
  static Future<bool> openSchoolPortal({String path = ''}) async {
    final cleanPath = path.isNotEmpty && !path.startsWith('/') ? '/$path' : path;
    final fullUrl = '$schoolWebsite$cleanPath';
    final url = Uri.parse(fullUrl);
    if (await canLaunchUrl(url)) {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}
