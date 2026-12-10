import 'package:mockito/annotations.dart';
import 'package:quick_sender_app/provider/persistence_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

@GenerateNiceMocks([
  MockSpec<PersistenceService>(),
  MockSpec<SharedPreferences>(),
])
void main() {}
