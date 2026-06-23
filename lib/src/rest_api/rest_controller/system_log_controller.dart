import 'package:drift/extensions/native.dart';
import 'package:flutter_artist_core/flutter_artist_core.dart';
import 'package:msw_dio_interceptor/msw_dio_interceptor.dart';

import '../../../database.dart';
import '../../model/model.dart';
import '../../utils/mock_response_utils.dart';
import '_to_json.dart';

// *****************************************************************************
// *****************************************************************************

void systemLogRestApiRegister() {
  // ListData<int>
  MockRegistry.register(
    MockRule(
      path: '/rest/list/system-log-id/multi-create',
      method: 'POST',
      handler: (MockRequest request) async {
        try {
          return await createMultiSystemLog(request);
        } catch (e) {
          return MockResponseUtils.handleError(e);
        }
      },
    ),
  );
  MockRegistry.register(
    MockRule(
      path: '/rest/page/system-log-info/search',
      method: 'GET',
      handler: (MockRequest request) async {
        try {
          return await getSystemLogInfoPage(request);
        } catch (e) {
          return MockResponseUtils.handleError(e);
        }
      },
    ),
  );
  MockRegistry.register(
    MockRule(
      path: '/rest/page/system-log-info/fetch-by-ids',
      method: 'POST',
      handler: (MockRequest request) async {
        try {
          return await getSystemLogInfoListByIds(request);
        } catch (e) {
          return MockResponseUtils.handleError(e);
        }
      },
    ),
  );
  // /rest/record/system-log-data/123
  MockRegistry.register(
    MockRule.regex(
      pattern: '/rest/record/system-log-data/\\d+',
      method: 'GET',
      handler: (MockRequest request) async {
        try {
          final systemLogId = int.parse(request.path.split('/').last);
          return await getSystemLogDetail(request, systemLogId);
        } catch (e) {
          return MockResponseUtils.handleError(e);
        }
      },
    ),
  );
  //
  MockRegistry.register(
    MockRule.regex(
      pattern: '/rest/action/system-log/delete/\\d+',
      method: 'DELETE',
      handler: (MockRequest request) async {
        try {
          final systemLogId = int.parse(request.path.split('/').last);
          return await deleteSystemLog(request, systemLogId);
        } catch (e) {
          return MockResponseUtils.handleError(e);
        }
      },
    ),
  );
}

// *****************************************************************************
// *****************************************************************************

Future<MockResponse> getSystemLogInfoPage(MockRequest request) async {
  // "currentPage": 1,
  // "pageSize": 20,
  // "searchText": null
  Map<String, dynamic> queryParameters = request.query;
  int currentPage = queryParameters["currentPage"];
  int pageSize = queryParameters["pageSize"];
  String searchText = queryParameters["searchText"] ?? "";
  //
  final SharedDatabase db = await getSharedDatabase();

  List<SystemLogData> allSystemLogDatas = await (db.select(
    db.systemLog,
  )..where((e) => e.content.containsCase(searchText))).get();
  //
  PageData<SystemLogData> pageData = PageData.calculate(
    currentPage: currentPage,
    pageSize: pageSize,
    allItems: allSystemLogDatas,
  );
  PageData<SystemLogInfo> page = pageData.convert(
    converter: (systemLogData) => SystemLogInfo.fromEntity(systemLogData),
  );
  return MockResponse.json(pageDataToJson(page));
}

// *****************************************************************************
// *****************************************************************************

Future<MockResponse> getSystemLogInfoListByIds(MockRequest request) async {
  Map<String, dynamic> body = request.body;
  final List<int> ids = (body['ids'] as List).cast<int>();
  //
  final SharedDatabase db = await getSharedDatabase();
  List<SystemLogData> allSystemLogDatas = await (db.select(
    db.systemLog,
  )..where((e) => e.id.isIn(ids))).get();
  //
  ListData<SystemLogData> listData = ListData(items: allSystemLogDatas);
  ListData<SystemLogInfo> page = listData.convert(
    converter: (systemLogData) => SystemLogInfo.fromEntity(systemLogData),
  );
  return MockResponse.json(listDataToJson(page));
}

// *****************************************************************************
// *****************************************************************************

// SystemLogDetail.
Future<MockResponse> getSystemLogDetail(
  MockRequest request,
  int systemLogId,
) async {
  final SharedDatabase db = await getSharedDatabase();

  final SystemLogData? entity = await db.systemLogDAO.findById(systemLogId);
  //

  if (entity == null) {
    return MockResponse.json({});
  }
  SystemLogDetail detail = SystemLogDetail.fromEntity(entity);
  return MockResponse.json(detail.toJson());
}

// *****************************************************************************
// *****************************************************************************

Future<MockResponse> deleteSystemLog(
  MockRequest request,
  int systemLogId,
) async {
  final SharedDatabase db = await getSharedDatabase();
  //
  final SystemLogData? systemLog = await db.systemLogDAO.findById(systemLogId);
  if (systemLog == null) {
    return MockResponse.json({});
  }
  //
  await db.systemLogDAO.deleteById(systemLogId);
  return MockResponse.json({});
}

// *****************************************************************************
// *****************************************************************************

Future<MockResponse> createMultiSystemLog(MockRequest request) async {
  final SharedDatabase db = await getSharedDatabase();
  //
  final List<int> systemLogIds = [];
  for (int i = 0; i < 2; i++) {
    final systemLogId = await db
        .into(db.systemLog)
        .insert(
          SystemLogCompanion.insert(
            createDateTime: DateTime.now(),
            severity: 'info',
            content: 'Test System Log ${DateTime.now()}',
          ),
        );
    systemLogIds.add(systemLogId);
  }
  return MockResponse.json({"items": systemLogIds});
}

// *****************************************************************************
// *****************************************************************************
