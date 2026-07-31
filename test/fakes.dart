import 'package:popbrain_ads_sdk/src/api_result.dart';
import 'package:popbrain_ads_sdk/src/popbrain_api_client.dart';
import 'package:popbrain_ads_sdk/src/popbrain_platform.dart';

/// In-memory stand-in for the Android side.
class FakePlatform extends PopbrainPlatform {
  FakePlatform({Map<String, Object?>? state}) : state = {...?state};

  final Map<String, Object?> state;

  ReferrerFetch fetchResult = const ReferrerFetch.unavailable('not configured');
  int fetchCount = 0;

  @override
  Future<ReferrerFetch> fetchInstallReferrer() async {
    fetchCount++;
    return fetchResult;
  }

  @override
  Future<Map<String, Object?>> loadState() async => {...state};

  @override
  Future<void> saveState(Map<String, Object?> changes) async {
    changes.forEach((key, value) {
      if (value == null) {
        state.remove(key);
      } else {
        state[key] = value;
      }
    });
  }
}

typedef GetCall = ({String path, Map<String, String> query});
typedef PostCall = ({String path, String body});

class FakeApi implements PopbrainApi {
  final List<GetCall> gets = [];
  final List<PostCall> posts = [];

  ApiResult getResult = const ApiSuccess(200);
  ApiResult postResult = const ApiSuccess(200);

  /// Consumed in order when set, so a retry sequence can be scripted.
  List<ApiResult>? postResults;

  @override
  Future<ApiResult> get(String path, Map<String, String> query, String label) async {
    gets.add((path: path, query: query));
    return getResult;
  }

  @override
  Future<ApiResult> postJson(String path, String json, String label) async {
    posts.add((path: path, body: json));
    final scripted = postResults;
    if (scripted != null && scripted.isNotEmpty) return scripted.removeAt(0);
    return postResult;
  }
}
