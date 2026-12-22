import 'format.dart';

/// Filtros das telas. O adiantamento e a tela precisam pedir o mesmo.
Map<String, dynamic> ownEmployeeQuery(int personId) => {
  'person_id': personId,
  'limit': 1,
};

Map<String, dynamic> calculationsQuery(int employeeId, DateTime day) => {
  'employee_id': employeeId,
  'starts_on': dayStamp(monthStart(day)),
  'ends_on': dayStamp(monthEnd(day)),
};

Map<String, dynamic> punchesQuery(int employeeId) => {
  'employee_id': employeeId,
  'limit': 100,
};

const requestsPageSize = 20;

Map<String, dynamic> requestsQuery({
  int page = 1,
  String kind = '',
  String status = '',
}) => {
  'page': page,
  'limit': requestsPageSize,
  if (kind.isNotEmpty) 'kind': kind,
  if (status.isNotEmpty) 'status': status,
};
