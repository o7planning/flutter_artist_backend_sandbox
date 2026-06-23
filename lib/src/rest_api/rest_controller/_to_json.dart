import 'package:flutter_artist_core/flutter_artist_core.dart';

Map<String, dynamic> listDataToJson<ITEM>(ListData<ITEM> listData) {
  return {"items": listData.items};
}

Map<String, dynamic> pageDataToJson<ITEM>(PageData<ITEM> pageData) {
  return {
    "items": pageData.items,
    "pagination": pageData.paginationInfo == null
        ? null
        : {
            "currentPage": pageData.paginationInfo!.currentPage,
            "pageSize": pageData.paginationInfo!.pageSize,
            "totalItems": pageData.paginationInfo!.totalItems,
            "totalPages": pageData.paginationInfo!.totalPages,
          },
  };
}
