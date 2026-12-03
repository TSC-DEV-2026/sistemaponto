import base64
from datetime import date, datetime
from types import SimpleNamespace
from zoneinfo import ZoneInfo

import pytest

from app.core.config import settings
from app.core.duration import show_duration
from app.core.exceptions import AppError
from app.repositories.workforce_repository import contains_pattern, employee_search_matches, filter_matches
from app.core.workforce import previous_end
from app.models.membership import Membership
from app.models.workforce import (
    Audit,
    Charge,
    Category,
    CategoryValue,
    Closing,
    ClosingEvent,
    ClosingMember,
    ClosingJourneyPin,
    Employee,
    EmployeeVigency,
    FaceEmbedding,
    FiscalFile,
    FiscalJob,
    Holiday,
    Job,
    Norm,
    HourBankEntry,
    Job,
    Journey,
    JourneyDay,
    JourneySpan,
    JourneyVersion,
    NoticeEmail,
    Notice,
    NoticePreference,
    Occurrence,
    Punch,
    Reason,
    RequestEvent,
    RequestPunch,
    Subscription,
    Team,
    TimeRequest,
    Unit,
)
from app.services.workforce_service import Scope, WorkforceService, clear_face_registry_cache

BR = ZoneInfo("America/Sao_Paulo")
TODAY = date(2026, 10, 7)
NOW = datetime(2026, 10, 7, 15, 0, tzinfo=ZoneInfo("UTC"))


class Memory:
    def __init__(self, capacity: int) -> None:
        self.rows: list = []
        self.seq = 1
        self.tenant = SimpleNamespace(
            id=1,
            employee_capacity=capacity,
            name="Empresa Teste",
            document="12345678000199",
        )
        self.memberships = [Membership(person_id=7, tenant_id=1, role="admin")]
        self.memberships[0].id = 1

    def add(self, row):
        if getattr(row, "id", None) is None:
            row.id = self.seq
            self.seq += 1
        if isinstance(row, Membership):
            if row not in self.memberships:
                self.memberships.append(row)
            return row
        if row not in self.rows:
            self.rows.append(row)
        return row

    def delete(self, row) -> None:
        self.rows = [item for item in self.rows if item is not row]

    def get_tenant(self, tenant_id: int):
        return self.tenant if tenant_id == 1 else None

    def membership(self, person_id: int, tenant_id: int):
        for row in self.memberships:
            if row.person_id == person_id and row.tenant_id == tenant_id:
                return row
        return None

    def admins(self, tenant_id: int):
        return self.role_memberships(tenant_id, "admin")

    def role_memberships(self, tenant_id: int, role: str):
        return [row for row in self.memberships if row.tenant_id == tenant_id and row.role == role]

    def preference_for(self, tenant_id: int, person_id: int, kind: str):
        for row in self.rows:
            if (
                isinstance(row, NoticePreference)
                and row.tenant_id == tenant_id
                and row.person_id == person_id
                and row.kind == kind
            ):
                return row
        return None

    def notice_between(self, tenant_id: int, person_id: int, kind: str, start: datetime, end: datetime):
        for row in self.rows:
            if (
                isinstance(row, Notice)
                and row.tenant_id == tenant_id
                and row.person_id == person_id
                and row.kind == kind
                and start <= row.created_at < end
            ):
                return row
        return None

    def email_between(self, tenant_id: int, person_id: int, kind: str, start: datetime, end: datetime):
        for row in self.rows:
            if (
                isinstance(row, NoticeEmail)
                and row.tenant_id == tenant_id
                and row.person_id == person_id
                and row.kind == kind
                and start <= row.created_at < end
            ):
                return row
        return None

    def employee_by_person(self, tenant_id: int, person_id: int):
        for row in self._of(Employee, tenant_id):
            if row.person_id == person_id:
                return row
        return None

    def open_closings(self, tenant_id: int):
        return [row for row in self._of(Closing, tenant_id) if row.status == "open"]

    def subscription_for(self, tenant_id: int):
        found = self._of(Subscription, tenant_id)
        return found[0] if found else None

    def open_charges(self, tenant_id: int):
        found = [row for row in self._of(Charge, tenant_id) if row.status == "open"]
        found.sort(key=lambda item: (item.due_on, item.id))
        return found

    def _of(self, model, tenant_id: int):
        return [row for row in self.rows if isinstance(row, model) and row.tenant_id == tenant_id]

    def list_rows(self, model, tenant_id: int, *, page: int, limit: int, equals: dict, descending: bool, employee_ids=None):
        if employee_ids is not None and len(employee_ids) == 0:
            return [], 0
        filters = dict(equals)
        search = filters.pop("q", None)
        found = []
        for row in self._of(model, tenant_id):
            if employee_ids is not None and row.employee_id not in employee_ids:
                continue
            if not all(filter_matches(key, getattr(row, key), value) for key, value in filters.items()):
                continue
            if search is not None and str(search).strip():
                needle = str(search).strip().casefold()
                name = str(getattr(row, "name", "") or "").casefold()
                code = str(getattr(row, "codigo_referencia", "") or "").casefold()
                if needle not in name and needle not in code:
                    continue
            found.append(row)
        if model is EmployeeVigency and descending:
            found.sort(key=lambda item: (item.valid_to is not None, -item.valid_from.toordinal(), -item.id))
        else:
            found.sort(key=lambda item: item.id, reverse=descending)
        total = len(found)
        start = (page - 1) * limit
        return found[start : start + limit], total

    def rows_in(self, model, tenant_id: int, ids):
        wanted = set(ids)
        return [row for row in self._of(model, tenant_id) if row.id in wanted]

    def get_row(self, model, tenant_id: int, row_id: int):
        for row in self._of(model, tenant_id):
            if row.id == row_id:
                return row
        return None

    def name_taken(self, model, tenant_id: int, name: str, *, exclude_id: int | None, scope: dict) -> bool:
        for row in self._of(model, tenant_id):
            if exclude_id is not None and row.id == exclude_id:
                continue
            if row.name == name and all(getattr(row, key) == value for key, value in scope.items()):
                return True
        return False

    def codigo_referencia_taken(
        self, model, tenant_id: int, codigo: str, *, exclude_id: int | None, scope: dict
    ) -> bool:
        for row in self._of(model, tenant_id):
            if exclude_id is not None and row.id == exclude_id:
                continue
            if getattr(row, "codigo_referencia", None) == codigo and all(
                getattr(row, key) == value for key, value in scope.items()
            ):
                return True
        return False

    def count_model(self, model, **equals) -> int:
        total = 0
        for row in self.rows:
            if isinstance(row, model) and all(getattr(row, key) == value for key, value in equals.items()):
                total += 1
        return total

    def list_employees(self, tenant_id: int, *, ids, page: int, limit: int, equals: dict, search: str | None = None):
        if ids is not None and len(ids) == 0:
            return [], 0
        found = []
        for row in self._of(Employee, tenant_id):
            if ids is not None and row.id not in ids:
                continue
            if not all(filter_matches(key, getattr(row, key), value) for key, value in equals.items()):
                continue
            if search and not employee_search_matches(row.full_name, row.cpf, row.registration_number, search):
                continue
            found.append(row)
        found.sort(key=lambda item: item.id)
        total = len(found)
        start = (page - 1) * limit
        return found[start : start + limit], total

    def labels_on(self, employee_ids: list[int], day: date):
        found: dict[int, dict] = {}
        rows = [
            row
            for row in self.rows
            if isinstance(row, EmployeeVigency)
            and row.employee_id in employee_ids
            and row.valid_from <= day
            and (row.valid_to is None or row.valid_to >= day)
        ]
        rows.sort(key=lambda item: (item.valid_from, item.id))
        for row in rows:
            found.setdefault(row.employee_id, {})[row.kind] = row
        return found

    def versions_for(self, tenant_id: int, journey_id: int):
        found = [row for row in self._of(JourneyVersion, tenant_id) if row.journey_id == journey_id]
        found.sort(key=lambda item: (item.valid_from, item.id))
        return found

    def latest_versions_for(self, tenant_id: int, journey_ids: list[int]):
        found = {}
        for journey_id in journey_ids:
            versions = self.versions_for(tenant_id, journey_id)
            if versions:
                found[journey_id] = versions[-1]
        return found

    def days_for(self, version_id: int):
        found = [row for row in self.rows if isinstance(row, JourneyDay) and row.version_id == version_id]
        found.sort(key=lambda item: (item.position, item.id))
        return found

    def days_for_versions(self, version_ids: list[int]):
        return {version_id: self.days_for(version_id) for version_id in version_ids}

    def spans_for(self, day_id: int):
        found = [row for row in self.rows if isinstance(row, JourneySpan) and row.day_id == day_id]
        found.sort(key=lambda item: (item.position, item.id))
        return found

    def spans_for_days(self, day_ids: list[int]):
        return {day_id: self.spans_for(day_id) for day_id in day_ids}

    def list_qr_employees(self, tenant_id: int, day: date, *, page: int, limit: int, ids):
        if ids is not None and len(ids) == 0:
            return [], 0
        found = []
        for row in self._of(Employee, tenant_id):
            if ids is not None and row.id not in ids:
                continue
            if row.clock_method != "qr":
                continue
            if not row.registration_number:
                continue
            unit = self.applicable(row.id, "unit", day)
            if unit is None or unit.reference_id is None:
                continue
            found.append(row)
        found.sort(key=lambda item: (item.full_name.casefold(), item.id))
        total = len(found)
        start = (page - 1) * limit
        return found[start : start + limit], total

    def list_fiscal_files(self, tenant_id: int, *, page: int, limit: int, equals: dict):
        found = []
        for row in self._of(FiscalFile, tenant_id):
            if not all(getattr(row, key) == value for key, value in equals.items()):
                continue
            found.append(row)
        found.sort(key=lambda item: item.id, reverse=True)
        total = len(found)
        start = (page - 1) * limit
        page_rows = found[start : start + limit]
        lean = []
        for row in page_rows:
            lean.append(
                SimpleNamespace(
                    id=row.id,
                    tenant_id=row.tenant_id,
                    kind=row.kind,
                    starts_on=row.starts_on,
                    ends_on=row.ends_on,
                    valid=row.valid,
                    invalidated_at=row.invalidated_at,
                    created_by_person_id=row.created_by_person_id,
                    created_at=row.created_at,
                )
            )
        return lean, total

    def vigencies_for_reference(self, tenant_id: int, kind: str, reference_id: int):
        return [
            row
            for row in self._of(EmployeeVigency, tenant_id)
            if row.kind == kind and row.reference_id == reference_id
        ]

    def open_vigency(self, employee_id: int, kind: str, category_id: int | None = None):
        for row in self.rows:
            if not isinstance(row, EmployeeVigency) or row.employee_id != employee_id or row.kind != kind or row.valid_to is not None:
                continue
            if category_id is not None and row.category_id != category_id:
                continue
            return row
        return None

    def open_manager(self, employee_id: int, reference_id: int):
        found = [
            row
            for row in self.rows
            if isinstance(row, EmployeeVigency)
            and row.employee_id == employee_id
            and row.kind == "manager"
            and row.reference_id == reference_id
            and row.valid_to is None
        ]
        return found[-1] if found else None

    def managers_on(self, employee_ids: list[int], day: date):
        rows = [
            row
            for row in self.rows
            if isinstance(row, EmployeeVigency)
            and row.employee_id in employee_ids
            and row.kind == "manager"
            and row.valid_from <= day
            and (row.valid_to is None or row.valid_to >= day)
        ]
        rows.sort(key=lambda item: (item.valid_from, item.id))
        chosen: dict[int, dict[int, EmployeeVigency]] = {}
        for row in rows:
            key = row.reference_id if row.reference_id is not None else -row.id
            chosen.setdefault(row.employee_id, {})[key] = row
        return {
            employee_id: sorted(items.values(), key=lambda item: (item.label.casefold(), item.id))
            for employee_id, items in chosen.items()
        }

    def employee_ids_managed_by(self, tenant_id: int, manager_id: int, day: date):
        found = []
        for row in self.rows:
            if (
                isinstance(row, EmployeeVigency)
                and row.tenant_id == tenant_id
                and row.kind == "manager"
                and row.reference_id == manager_id
                and row.valid_from <= day
                and (row.valid_to is None or row.valid_to >= day)
                and row.employee_id not in found
            ):
                found.append(row.employee_id)
        return found

    def category_named(self, tenant_id: int, name: str):
        for row in self._of(Category, tenant_id):
            if row.name == name:
                return row
        return None

    def rows_of(self, model, tenant_id: int):
        found = self._of(model, tenant_id)
        found.sort(key=lambda item: (getattr(item, "name", ""), item.id))
        return found

    def employees_with_values(self, tenant_id: int, category_id: int, day: date, reference_ids: set[int]) -> set[int]:
        rows = [
            row
            for row in self._of(EmployeeVigency, tenant_id)
            if row.kind == "category"
            and row.category_id == category_id
            and row.valid_from <= day
            and (row.valid_to is None or row.valid_to >= day)
        ]
        rows.sort(key=lambda item: (item.valid_from, item.id))
        chosen: dict[int, EmployeeVigency] = {}
        for row in rows:
            chosen[row.employee_id] = row
        return {employee_id for employee_id, row in chosen.items() if row.reference_id in reference_ids}

    def applicable_categories(self, employee_ids: list[int], day: date):
        if not employee_ids:
            return {}
        rows = [
            row
            for row in self.rows
            if isinstance(row, EmployeeVigency)
            and row.employee_id in employee_ids
            and row.kind == "category"
            and row.category_id is not None
            and row.valid_from <= day
            and (row.valid_to is None or row.valid_to >= day)
        ]
        rows.sort(key=lambda item: (item.valid_from, item.id))
        found: dict[int, dict[int, EmployeeVigency]] = {}
        for row in rows:
            found.setdefault(row.employee_id, {})[row.category_id] = row
        return found

    def applicable(self, employee_id: int, kind: str, day: date):
        rows = [
            row
            for row in self.rows
            if isinstance(row, EmployeeVigency)
            and row.employee_id == employee_id
            and row.kind == kind
            and row.valid_from <= day
            and (row.valid_to is None or row.valid_to >= day)
        ]
        rows.sort(key=lambda item: (item.valid_from, item.id))
        return rows[-1] if rows else None

    def applicable_ids(self, tenant_id: int, kind: str, day: date, *, reference_id: int | None = None, reference_ids: set[int] | None = None, label: str | None = None):
        rows = [
            row
            for row in self.rows
            if isinstance(row, EmployeeVigency)
            and row.tenant_id == tenant_id
            and row.kind == kind
            and row.valid_from <= day
            and (row.valid_to is None or row.valid_to >= day)
        ]
        rows.sort(key=lambda item: (item.valid_from, item.id))
        if kind == "manager":
            found = []
            seen: set[int] = set()
            for row in rows:
                if reference_ids is not None and row.reference_id not in reference_ids:
                    continue
                if reference_ids is None and reference_id is not None and row.reference_id != reference_id:
                    continue
                if row.employee_id in seen:
                    continue
                seen.add(row.employee_id)
                found.append(row.employee_id)
            return found
        chosen: dict[int, EmployeeVigency] = {}
        for row in rows:
            chosen[row.employee_id] = row
        found = []
        for employee_id, row in chosen.items():
            if reference_ids is not None and row.reference_id not in reference_ids:
                continue
            if reference_ids is None and reference_id is not None and row.reference_id != reference_id:
                continue
            if label is not None and row.label != label:
                continue
            found.append(employee_id)
        return found

    def employee_ids_for_team(self, tenant_id: int, team_id: int, day: date):
        return [
            row.employee_id
            for row in self.rows
            if isinstance(row, EmployeeVigency)
            and row.tenant_id == tenant_id
            and row.kind == "team"
            and row.reference_id == team_id
            and row.valid_from <= day
            and (row.valid_to is None or row.valid_to >= day)
        ]

    def count_active(self, tenant_id: int, day: date) -> int:
        ids = set()
        for row in self._of(EmployeeVigency, tenant_id):
            if row.kind != "status" or row.label != "active":
                continue
            current = row.valid_from <= day and (row.valid_to is None or row.valid_to >= day)
            scheduled = row.valid_to is None and row.valid_from > day
            if current or scheduled:
                ids.add(row.employee_id)
        return len(ids)

    def count_punches_between(self, tenant_id: int, start: datetime, end: datetime) -> int:
        return sum(
            1
            for row in self._of(Punch, tenant_id)
            if row.valid and start <= row.occurred_at < end
        )

    def punch_counts(self, tenant_id: int, start: datetime, end: datetime):
        counts: dict[int, int] = {}
        for row in self._of(Punch, tenant_id):
            if row.valid and start <= row.occurred_at < end:
                counts[row.employee_id] = counts.get(row.employee_id, 0) + 1
        return counts

    def valid_punches_in(self, tenant_id: int, start: datetime, end: datetime):
        found = [row for row in self._of(Punch, tenant_id) if row.valid and start <= row.occurred_at < end]
        found.sort(key=lambda item: (item.occurred_at, item.id))
        return found

    def punch_at(self, tenant_id: int, employee_id: int, occurred_at: datetime):
        for row in self._of(Punch, tenant_id):
            if row.employee_id == employee_id and row.occurred_at == occurred_at:
                return row
        return None

    def employee_by_cpf(self, tenant_id: int, cpf: str):
        for row in self._of(Employee, tenant_id):
            if row.cpf == cpf:
                return row
        return None

    def employees_cpf_map(self, tenant_id: int):
        return {row.cpf: row for row in self._of(Employee, tenant_id)}

    def fiscal_job(self, job_id: int):
        for row in self.rows:
            if isinstance(row, FiscalJob) and row.id == job_id:
                return row
        return None

    def employee_by_registration(self, tenant_id: int, registration: str):
        for row in self._of(Employee, tenant_id):
            if row.registration_number == registration:
                return row
        return None

    def list_face_embeddings(self, tenant_id: int, *, page: int, limit: int, updated_since=None):
        found = []
        for row in self._of(FaceEmbedding, tenant_id):
            employee = self.get_row(Employee, tenant_id, row.employee_id)
            if employee is None or employee.clock_method != "face":
                continue
            if updated_since is not None and getattr(row, "updated_at", None) is not None and row.updated_at <= updated_since:
                continue
            found.append((row, employee))
        found.sort(key=lambda item: item[0].id)
        total = len(found)
        start = (page - 1) * limit
        return found[start : start + limit], total

    def list_face_embeddings_for_tenants(self, tenant_ids, *, page: int, limit: int, updated_since=None):
        found = []
        for tenant_id in tenant_ids:
            rows, _total = self.list_face_embeddings(tenant_id, page=1, limit=10_000, updated_since=updated_since)
            found.extend(rows)
        found.sort(key=lambda item: (item[0].tenant_id, item[0].id))
        total = len(found)
        start = (page - 1) * limit
        return found[start : start + limit], total

    def face_registry_rows(self, tenant_id: int):
        found = []
        for row in self._of(FaceEmbedding, tenant_id):
            employee = self.get_row(Employee, tenant_id, row.employee_id)
            if employee is None or employee.clock_method != "face":
                continue
            found.append((row, employee.id))
        found.sort(key=lambda item: item[0].id)
        return found

    def punches_between(self, tenant_id: int, employee_id: int, start: datetime, end: datetime):
        found = [
            row
            for row in self._of(Punch, tenant_id)
            if row.employee_id == employee_id and start <= row.occurred_at < end
        ]
        found.sort(key=lambda item: (item.occurred_at, item.id))
        return found

    def list_punches(
        self,
        tenant_id: int,
        *,
        page: int,
        limit: int,
        equals: dict,
        occurred_from: datetime | None = None,
        occurred_to: datetime | None = None,
        descending: bool = True,
        employee_ids: list[int] | None = None,
    ):
        if employee_ids is not None and len(employee_ids) == 0:
            return [], 0
        found = []
        for row in self._of(Punch, tenant_id):
            if employee_ids is not None and row.employee_id not in employee_ids:
                continue
            if not all(filter_matches(key, getattr(row, key), value) for key, value in equals.items()):
                continue
            if occurred_from is not None and row.occurred_at < occurred_from:
                continue
            if occurred_to is not None and row.occurred_at >= occurred_to:
                continue
            found.append(row)
        found.sort(key=lambda item: (item.occurred_at, item.id), reverse=descending)
        total = len(found)
        start = (page - 1) * limit
        return found[start : start + limit], total

    def valid_punches_between(self, tenant_id: int, employee_id: int, start: datetime, end: datetime):
        found = [
            row
            for row in self._of(Punch, tenant_id)
            if row.employee_id == employee_id and row.valid and start <= row.occurred_at < end
        ]
        found.sort(key=lambda item: (item.occurred_at, item.id))
        return found

    def vigencies_between(self, tenant_id: int, employee_id: int, kind: str, start: date, end: date):
        found = [
            row
            for row in self._of(EmployeeVigency, tenant_id)
            if row.employee_id == employee_id
            and row.kind == kind
            and row.valid_from <= end
            and (row.valid_to is None or row.valid_to >= start)
        ]
        found.sort(key=lambda item: (item.valid_from, item.id))
        return found

    def holidays_between(self, tenant_id: int, start: date, end: date):
        return [
            row
            for row in self._of(Holiday, tenant_id)
            if start <= row.holiday_date <= end
        ]

    def occurrences_between(self, tenant_id: int, employee_id: int, start: date, end: date):
        found = [
            row
            for row in self._of(Occurrence, tenant_id)
            if row.employee_id == employee_id and row.starts_on <= end and row.ends_on >= start
        ]
        found.sort(key=lambda item: item.id)
        return found

    def hour_bank_entries_for(self, tenant_id: int, employee_id: int):
        found = [
            row
            for row in self._of(HourBankEntry, tenant_id)
            if row.employee_id == employee_id
        ]
        found.sort(key=lambda item: (item.entry_on, item.id))
        return found

    def delete_members_for_closing(self, closing_id: int) -> None:
        self.rows = [
            row for row in self.rows if not (isinstance(row, ClosingMember) and row.closing_id == closing_id)
        ]

    def delete_closing_entries(self, closing_id: int) -> None:
        self.rows = [
            row
            for row in self.rows
            if not (isinstance(row, HourBankEntry) and getattr(row, "closing_id", None) == closing_id)
        ]

    def request_punches_for(self, request_ids: list[int]):
        found: dict[int, list] = {}
        rows = [row for row in self.rows if isinstance(row, RequestPunch) and row.request_id in request_ids]
        rows.sort(key=lambda item: (item.position, item.id))
        for row in rows:
            found.setdefault(row.request_id, []).append(row)
        return found

    def count_requests(self, tenant_id: int, *, kind: str, status: str) -> int:
        return sum(1 for row in self._of(TimeRequest, tenant_id) if row.kind == kind and row.status == status)

    def closing_for(self, tenant_id: int, year: int, month: int):
        for row in self._of(Closing, tenant_id):
            if int(row.year) == year and int(row.month) == month:
                return row
        return None

    def closing_overlapping(self, tenant_id: int, start: date, end: date):
        found = self.overlapping_closings(tenant_id, start, end)
        return found[0] if found else None

    def overlapping_closings(self, tenant_id: int, start: date, end: date):
        return [row for row in self._of(Closing, tenant_id) if row.starts_on <= end and row.ends_on >= start]

    def member_ids(self, closing_id: int) -> list[int]:
        return [row.employee_id for row in self.rows if isinstance(row, ClosingMember) and row.closing_id == closing_id]

    def list_closing_members(
        self,
        tenant_id: int,
        closing_id: int,
        *,
        page: int,
        limit: int,
        finish: date,
        starts_on: date,
        hour_bank: bool | None = None,
        employee_id: int | None = None,
    ):
        members = set(self.member_ids(closing_id))
        found = []
        for row in self._of(Employee, tenant_id):
            if members and row.id not in members:
                continue
            if hour_bank is not None and bool(row.hour_bank) != hour_bank:
                continue
            if employee_id is not None and row.id != employee_id:
                continue
            if row.admission_date > finish:
                continue
            day_start = row.admission_date if row.admission_date > starts_on else starts_on
            if day_start > finish:
                continue
            found.append(row)
        found.sort(key=lambda item: (item.full_name.casefold(), item.id))
        total = len(found)
        start = (page - 1) * limit
        return found[start : start + limit], total

    def employee_ids_overlapping(
        self,
        tenant_id: int,
        kind: str,
        starts_on: date,
        ends_on: date,
        *,
        reference_ids: set[int] | None = None,
        label: str | None = None,
    ):
        found = set()
        for row in self.rows:
            if not isinstance(row, EmployeeVigency):
                continue
            if row.tenant_id != tenant_id or row.kind != kind:
                continue
            if row.valid_from > ends_on:
                continue
            if row.valid_to is not None and row.valid_to < starts_on:
                continue
            if reference_ids is not None and row.reference_id not in reference_ids:
                continue
            if label is not None and row.label != label:
                continue
            found.add(row.employee_id)
        return found

    def closed_for_employee(self, tenant_id: int, day: date, employee_id: int):
        for row in self._of(Closing, tenant_id):
            if row.status == "closed" and row.starts_on <= day <= row.ends_on:
                members = self.member_ids(row.id)
                if not members or employee_id in members:
                    return row
        return None

    def count_unread_notices(self, tenant_id: int, person_id: int) -> int:
        return sum(
            1
            for row in self._of(Notice, tenant_id)
            if row.person_id == person_id and row.read_at is None
        )

    def list_closings_for_employee(
        self,
        tenant_id: int,
        employee_id: int,
        *,
        page: int,
        limit: int,
        equals: dict,
        descending: bool,
    ):
        found = []
        for row in self._of(Closing, tenant_id):
            members = self.member_ids(row.id)
            if members and employee_id not in members:
                continue
            if all(filter_matches(key, getattr(row, key), value) for key, value in equals.items()):
                found.append(row)
        found.sort(key=lambda item: item.id, reverse=descending)
        total = len(found)
        start = (page - 1) * limit
        return found[start : start + limit], total

    def closed_exact(self, tenant_id: int, start: date, end: date):
        for row in self._of(Closing, tenant_id):
            if row.status == "closed" and row.starts_on == start and row.ends_on == end:
                return row
        return None

    def fiscal_files_overlapping(self, tenant_id: int, start: date, end: date):
        return [
            row
            for row in self._of(FiscalFile, tenant_id)
            if row.valid and row.starts_on <= end and row.ends_on >= start
        ]

    def closed_covering(self, tenant_id: int, day: date):
        for row in self._of(Closing, tenant_id):
            if row.status == "closed" and row.starts_on <= day <= row.ends_on:
                return row
        return None

    def closed_periods(self, tenant_id: int):
        return [row for row in self._of(Closing, tenant_id) if row.status == "closed"]

    def pins_for(self, closing_id: int, journey_id: int):
        found = [
            row
            for row in self.rows
            if isinstance(row, ClosingJourneyPin) and row.closing_id == closing_id and row.journey_id == journey_id
        ]
        found.sort(key=lambda item: (item.covers_from, item.id))
        return found

    def pin_on(self, closing_id: int, journey_id: int, day: date):
        found = [row for row in self.pins_for(closing_id, journey_id) if row.covers_from <= day]
        return found[-1] if found else None

    def version_is_pinned(self, version_id: int) -> bool:
        return any(isinstance(row, ClosingJourneyPin) and row.version_id == version_id for row in self.rows)

    def delete_pins_for_closing(self, closing_id: int) -> None:
        self.rows = [
            row for row in self.rows if not (isinstance(row, ClosingJourneyPin) and row.closing_id == closing_id)
        ]

    def delete_pins_for_journey(self, journey_id: int) -> None:
        self.rows = [
            row for row in self.rows if not (isinstance(row, ClosingJourneyPin) and row.journey_id == journey_id)
        ]

    def pending_overlapping(self, tenant_id: int, start: date, end: date):
        found = []
        for row in self._of(TimeRequest, tenant_id):
            if row.status != "pending" or row.starts_on is None:
                continue
            finish = row.ends_on or row.starts_on
            if row.starts_on <= end and finish >= start:
                found.append(row)
        return found

    def blocking_occurrences(self, tenant_id: int, start: date, end: date):
        return [
            row
            for row in self._of(Occurrence, tenant_id)
            if row.kind in {"allowances", "certificates", "allowance", "certificate"} and row.starts_on <= end and row.ends_on >= start
        ]

    def events_for(self, request_ids: list[int]):
        found: dict[int, list] = {}
        for row in self.rows:
            if isinstance(row, RequestEvent) and row.request_id in request_ids:
                found.setdefault(row.request_id, []).append(row)
        return found

    def closing_events_for(self, closing_ids: list[int]):
        found: dict[int, list] = {}
        for row in self.rows:
            if isinstance(row, ClosingEvent) and row.closing_id in closing_ids:
                found.setdefault(row.closing_id, []).append(row)
        return found

    def reasons_active(self, tenant_id: int, kind: str) -> int:
        return sum(
            1
            for row in self._of(Reason, tenant_id)
            if row.kind == kind and row.active
        )


BOUND: dict[str, int] = {}


def _digits(value: str) -> str:
    return "".join(character for character in value if character.isdigit())


class Directory:
    def __init__(self) -> None:
        self.upserts: list[dict] = []

    def upsert_person(self, *, cpf, email, full_name, password, redirect_url):
        self.upserts.append(
            {
                "cpf": cpf,
                "email": email,
                "full_name": full_name,
                "password": password,
                "redirect_url": redirect_url,
            }
        )
        known = BOUND.get(cpf)
        if known is not None:
            return known, False
        if not email:
            raise AppError(400, "Informe o e-mail")
        person_id = 100 + len(BOUND)
        used = set(BOUND.values())
        while person_id in used:
            person_id += 1
        BOUND[cpf] = person_id
        return person_id, True


def photo(marker: bytes = b"self") -> str:
    return base64.b64encode(b"\xff\xd8\xff" + marker).decode()


def fake_embed(data: bytes) -> list[float]:
    vector = [0.0] * 512
    if b"other" in data:
        vector[1] = 1.0
    elif b"bia" in data:
        vector[2] = 1.0
    else:
        vector[0] = 1.0
    return vector


class KeptFiles:
    def __init__(self) -> None:
        self.bodies: dict[str, bytes] = {}
        self._n = 0

    def _keep(self, key: str, body: bytes) -> str:
        self.bodies[key] = body
        return key

    def save_punch(self, day: date, body: bytes) -> str:
        self._n += 1
        return self._keep(f"marcacoes/{day.isoformat()}/{self._n}.jpg", body)

    def save_reference(self, body: bytes) -> str:
        self._n += 1
        return self._keep(f"referencias/{self._n}.jpg", body)

    def presign_get(self, key: str, expires_in: int = 60, *, tenant_id: int | None = None) -> str:
        from app.core.object_keys import key_belongs_to_tenant

        if tenant_id is not None and not key_belongs_to_tenant(key, tenant_id):
            raise AppError(404, "Arquivo não encontrado")
        return f"https://files.example/{key}"


def service(capacity: int = 10) -> tuple[WorkforceService, Memory]:
    clear_face_registry_cache()
    repo = Memory(capacity)
    return (
        WorkforceService(
            repo,
            authenticator=Directory(),
            today=lambda: TODAY,
            clock=lambda: NOW,
            embedder=fake_embed,
            files=KeptFiles(),
            inline_jobs=True,
        ),
        repo,
    )


def admin() -> Scope:
    return Scope(person_id=7, tenant_id=1, role="admin")


def scope(person_id: int, role: str) -> Scope:
    return Scope(person_id=person_id, tenant_id=1, role=role)


def at(hour: int, minute: int, day: int = 6) -> datetime:
    return datetime(2026, 10, day, hour, minute, tzinfo=BR)


def adjustment(moments: list[datetime], note: str | None = None) -> dict:
    return {
        "kind": "adjustment",
        "reason_id": None,
        "note": note,
        "starts_on": None,
        "ends_on": None,
        "occurred_at": None,
        "punches": moments,
    }


def employee_payload(cpf: str = "12345678901", person_id: int | None = 7):
    digits = _digits(cpf)
    email = None
    if person_id is None:
        BOUND.pop(digits, None)
        email = f"{digits}@example.com"
    else:
        BOUND[digits] = person_id
    return {
        "full_name": "Ana Lima",
        "cpf": cpf,
        "email": email,
        "admission_date": date(2026, 10, 1),
        "note": None,
    }


def test_vigencia_anterior_termina_no_dia_previo():
    assert previous_end(date(2026, 1, 1), date(2026, 9, 1)) == date(2026, 8, 31)


def _one_day(name: str, end: str) -> dict:
    return {"name": name, "days": [{"off": False, "spans": [{"starts_at": "08:00", "ends_at": end}]}], "note": None}


def test_excluir_jornada_devolve_o_periodo_a_escala_anterior():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    short = workforce.create_named(Journey, admin(), _one_day("Curta", "12:00"))
    long = workforce.create_named(Journey, admin(), _one_day("Longa", "17:00"))
    first = workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "journey", "reference_id": short.id, "label": None, "valid_from": date(2026, 10, 1), "cycle_day": 1, "note": None},
    )
    second = workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "journey", "reference_id": long.id, "label": None, "valid_from": date(2026, 10, 6), "cycle_day": 1, "note": None},
    )
    assert first.valid_to == date(2026, 10, 5)
    before = workforce.calculations(admin(), person["id"], date(2026, 10, 5), date(2026, 10, 6))
    assert day_result(before, date(2026, 10, 5))["contracted_minutes"] == 4 * 60
    assert day_result(before, date(2026, 10, 6))["contracted_minutes"] == 9 * 60
    workforce.delete_vigency(admin(), second.id)
    assert first.valid_to is None
    after = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))
    assert day_result(after, date(2026, 10, 6))["contracted_minutes"] == 4 * 60
    with pytest.raises(AppError) as caught:
        workforce.delete_vigency(admin(), first.id)
    assert caught.value.status_code == 409
    assert caught.value.message == "Mantenha ao menos uma jornada."


def test_excluir_movimentacao_do_meio_estende_a_anterior_ate_a_seguinte():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    jobs = [workforce.create_named(Job, admin(), {"name": name, "note": None}) for name in ("Caixa", "Gerente", "Supervisor")]
    starts = (date(2026, 10, 1), date(2026, 10, 6), date(2026, 10, 10))
    rows = [
        workforce.create_vigency(
            admin(),
            {"employee_id": person["id"], "kind": "job", "reference_id": job.id, "label": None, "valid_from": start, "note": None},
        )
        for job, start in zip(jobs, starts)
    ]
    workforce.delete_vigency(admin(), rows[1].id)
    assert rows[0].valid_to == date(2026, 10, 9)
    assert rows[2].valid_from == date(2026, 10, 10)
    assert rows[2].valid_to is None


def test_excluir_equipe_reabre_a_empresa_da_equipe_anterior():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    matriz = workforce.create_named(Unit, admin(), {"name": "Matriz"})
    filial = workforce.create_named(Unit, admin(), {"name": "Filial"})
    loja = workforce.create_named(Team, admin(), {"name": "Loja", "unit_id": matriz.id, "note": None})
    caixa = workforce.create_named(Team, admin(), {"name": "Caixa", "unit_id": filial.id, "note": None})
    first = workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "team", "reference_id": loja.id, "label": None, "valid_from": date(2026, 10, 1), "note": None},
    )
    second = workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "team", "reference_id": caixa.id, "label": None, "valid_from": date(2026, 10, 6), "note": None},
    )
    workforce.delete_vigency(admin(), second.id)
    units = [row for row in repo.rows if isinstance(row, EmployeeVigency) and row.kind == "unit"]
    assert first.valid_to is None
    assert len(units) == 1
    assert units[0].label == "Matriz"
    assert units[0].valid_to is None


def test_capacidade_bloqueia_o_funcionario_extra():
    workforce, _repo = service(1)
    workforce.create_employee(admin(), employee_payload())
    with pytest.raises(AppError) as caught:
        workforce.create_employee(admin(), employee_payload("10987654321", None))
    assert caught.value.status_code == 409


def test_norma_entra_na_ficha_do_funcionario():
    workforce, _repo = service(1)
    person = workforce.create_employee(admin(), employee_payload())
    norm = workforce.create_named(
        Norm,
        admin(),
        {
            "name": "CCT Comerciários 2026",
            "union_name": "Sindicato dos Comerciários",
            "kind": "convention",
            "valid_from": TODAY,
            "valid_to": None,
            "note": "Tolerância de 10 minutos.",
        },
    )
    workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "norm", "reference_id": norm.id, "label": None, "valid_from": TODAY, "note": None},
    )
    shown = workforce.get_employee(admin(), person["id"])
    assert shown["norm_label"] == "CCT Comerciários 2026"


def test_nome_da_norma_acompanha_o_cadastro():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    norm = workforce.create_named(
        Norm,
        admin(),
        {"name": "Convenção padrão", "union_name": "Sindicato", "kind": "convention", "valid_from": TODAY},
    )
    workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "norm", "reference_id": norm.id, "label": None, "valid_from": TODAY, "note": None},
    )
    workforce.update_named(Norm, admin(), norm.id, {"name": "CCT 2026"})
    assert workforce.get_employee(admin(), person["id"])["norm_label"] == "CCT 2026"
    listed, _total = workforce.list_vigencies(admin(), 1, 10, {"employee_id": person["id"], "kind": "norm"})
    assert listed[0].label == "CCT 2026"


def test_vigencias_listam_a_atual_primeiro():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    jobs = [workforce.create_named(Job, admin(), {"name": name, "note": None}) for name in ("Caixa", "Gerente")]
    workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "job", "reference_id": jobs[0].id, "label": None, "valid_from": date(2026, 10, 1), "note": None},
    )
    workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "job", "reference_id": jobs[1].id, "label": None, "valid_from": date(2026, 10, 6), "note": None},
    )
    listed, _total = workforce.list_vigencies(admin(), 1, 10, {"employee_id": person["id"], "kind": "job"})
    assert [item.label for item in listed] == ["Gerente", "Caixa"]
    assert listed[0].valid_to is None


def test_norma_grava_tolerancia_intervalo_e_noturno():
    workforce, _repo = service(1)
    norm = workforce.create_named(
        Norm,
        admin(),
        {"name": "CCT 2026", "union_name": "Sindicato", "kind": "convention", "valid_from": TODAY},
    )
    assert norm.tolerance_minutes == 10
    assert norm.minimum_interval == "01:00"
    assert norm.night_start == "22:00"
    assert norm.night_end == "05:00"
    assert norm.night_additional_percent == 20
    updated = workforce.update_named(
        Norm,
        admin(),
        norm.id,
        {
            "tolerance_minutes": 15,
            "minimum_interval": "1:30",
            "night_start": "21:00",
            "night_end": "06:00",
            "night_additional_percent": 30,
        },
    )
    assert updated.tolerance_minutes == 15
    assert updated.minimum_interval == "01:30"
    assert updated.night_start == "21:00"
    assert updated.night_end == "06:00"
    assert updated.night_additional_percent == 30
    renamed = workforce.update_named(Norm, admin(), norm.id, {"name": "CCT nova"})
    assert renamed.tolerance_minutes == 15
    assert renamed.minimum_interval == "01:30"
    assert renamed.night_additional_percent == 30
    with pytest.raises(AppError) as caught:
        workforce.update_named(Norm, admin(), norm.id, {"minimum_interval": "13:00"})
    assert caught.value.status_code == 400
    with pytest.raises(AppError) as caught:
        workforce.update_named(Norm, admin(), norm.id, {"night_start": "25:00"})
    assert caught.value.status_code == 400
    with pytest.raises(AppError) as caught:
        workforce.update_named(Norm, admin(), norm.id, {"night_additional_percent": 120})
    assert caught.value.status_code == 400


def test_desligamento_libera_a_vaga():
    workforce, _repo = service(1)
    first = workforce.create_employee(admin(), employee_payload("12345678901", None))
    workforce.create_vigency(
        admin(),
        {"employee_id": first["id"], "kind": "status", "reference_id": None, "label": "dismissed", "valid_from": TODAY, "note": None},
    )
    second = workforce.create_employee(admin(), employee_payload("10987654321", None))
    assert second["situation"] == "active"


def test_consulta_de_agosto_usa_a_jornada_da_epoca():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    first = workforce.create_named(Job, admin(), {"name": "Auxiliar"})
    second = workforce.create_named(Job, admin(), {"name": "Analista"})
    workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "job", "reference_id": first.id, "label": None, "valid_from": date(2026, 1, 1), "note": None},
    )
    workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "job", "reference_id": second.id, "label": None, "valid_from": date(2026, 9, 1), "note": None},
    )
    august = repo.applicable(person["id"], "job", date(2026, 8, 15))
    september = repo.applicable(person["id"], "job", date(2026, 9, 2))
    assert august is not None and august.label == "Auxiliar"
    assert september is not None and september.label == "Analista"


def test_solicitacao_pendente_nao_cria_marcacao():
    workforce, repo = service()
    workforce.create_employee(admin(), employee_payload())
    workforce.create_request(
        admin(),
        {
            "kind": "adjustment",
            "reason_id": None,
            "note": "Esqueci a saída",
            "starts_on": None,
            "ends_on": None,
            "occurred_at": datetime(2026, 10, 6, 21, 3, tzinfo=BR),
        },
    )
    assert repo.count_model(Punch, tenant_id=1) == 0


def test_aprovacao_de_ajuste_grava_a_marcacao():
    workforce, repo = service()
    workforce.create_employee(admin(), employee_payload())
    created = workforce.create_request(
        admin(),
        {
            "kind": "adjustment",
            "reason_id": None,
            "note": None,
            "starts_on": None,
            "ends_on": None,
            "occurred_at": datetime(2026, 10, 6, 21, 3, tzinfo=BR),
        },
    )
    assert created["full_name"] == "Ana Lima"
    listed, total = workforce.list_requests(admin(), 1, 20, {})
    assert total == 1
    assert listed[0]["full_name"] == "Ana Lima"
    workforce.decide_request(admin(), created["id"], {"status": "approved", "decision_note": None})
    assert repo.count_model(Punch, tenant_id=1) == 1
    assert repo.count_model(Occurrence, tenant_id=1) == 1
    punch = next(row for row in repo.rows if isinstance(row, Punch))
    assert punch.source == "approved_request"


def test_recusa_e_cancelamento_mantem_o_ponto():
    workforce, repo = service()
    workforce.create_employee(admin(), employee_payload())
    refused = workforce.create_request(
        admin(),
        {"kind": "allowance", "reason_id": None, "note": None, "starts_on": date(2026, 10, 6), "ends_on": None, "occurred_at": None},
    )
    workforce.decide_request(admin(), refused["id"], {"status": "rejected", "decision_note": "Sem documento"})
    cancelled = workforce.create_request(
        admin(),
        {"kind": "allowance", "reason_id": None, "note": None, "starts_on": date(2026, 10, 5), "ends_on": None, "occurred_at": None},
    )
    workforce.decide_request(admin(), cancelled["id"], {"status": "cancelled", "decision_note": None})
    assert repo.count_model(Punch, tenant_id=1) == 0
    assert repo.count_model(Occurrence, tenant_id=1) == 0


def test_periodo_fechado_bloqueia_marcacao():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as caught:
        workforce.create_punch(
            admin(),
            {"employee_id": person["id"], "occurred_at": datetime(2026, 10, 6, 12, 0, tzinfo=BR), "note": None},
        )
    assert caught.value.status_code == 409


def test_auditoria_registra_quem_alterou_a_funcao():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    job = workforce.create_named(Job, admin(), {"name": "Auxiliar"})
    workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "job", "reference_id": job.id, "label": None, "valid_from": date(2026, 10, 1), "note": None},
    )
    audits = [row for row in repo.rows if isinstance(row, Audit)]
    assert any(row.action == "Alteração de função" and row.person_id == 7 for row in audits)


def test_ajuste_pendente_guarda_o_dia_sem_alterar_marcacao():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    created = workforce.create_request(admin(), adjustment([at(8, 5), at(12, 0), at(13, 0), at(18, 0)]))
    assert created["punches"] == [at(8, 5), at(12, 0), at(13, 0), at(18, 0)]
    assert created["status"] == "pending"
    punches = [row for row in repo.rows if isinstance(row, Punch)]
    assert len(punches) == 1
    assert punches[0].valid is True
    assert punches[0].occurred_at == at(8, 0).astimezone(ZoneInfo("UTC"))


def test_aprovacao_substitui_as_marcacoes_validas_do_dia():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    other = workforce.create_employee(admin(), employee_payload("10987654321", None))
    morning = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    leaving = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(17, 0), "note": None})
    previous_day = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0, day=5), "note": None})
    neighbor = workforce.create_punch(
        scope(other["person_id"], "member"),
        {"employee_id": other["id"], "occurred_at": at(8, 0), "note": None},
    )
    created = workforce.create_request(admin(), adjustment([at(8, 12), at(12, 2), at(13, 1), at(18, 4)], "Esqueci a saída"))
    workforce.decide_request(admin(), created["id"], {"status": "approved", "decision_note": None})
    assert morning.valid is False and morning.voided_at == NOW
    assert leaving.valid is False and leaving.voided_at == NOW
    assert previous_day.valid is True and neighbor.valid is True
    current = [row for row in repo.rows if isinstance(row, Punch) and row.employee_id == person["id"] and row.valid]
    assert sorted(row.occurred_at for row in current) == [
        at(8, 0, day=5).astimezone(ZoneInfo("UTC")),
        at(8, 12).astimezone(ZoneInfo("UTC")),
        at(12, 2).astimezone(ZoneInfo("UTC")),
        at(13, 1).astimezone(ZoneInfo("UTC")),
        at(18, 4).astimezone(ZoneInfo("UTC")),
    ]
    replaced = [row for row in current if row.occurred_at != previous_day.occurred_at]
    assert {row.source for row in replaced} == {"approved_request"}
    assert {row.request_id for row in replaced} == {created["id"]}
    audits = [row for row in repo.rows if isinstance(row, Audit) and row.action == "Correção de marcação"]
    assert len(audits) == 1 and audits[0].new_label == "solicitação"
    assert repo.count_model(Punch, tenant_id=1) == 8


def test_recusa_mantem_as_marcacoes_que_valem():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    original = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    created = workforce.create_request(admin(), adjustment([at(9, 0)]))
    workforce.decide_request(admin(), created["id"], {"status": "rejected", "decision_note": None})
    assert original.valid is True
    assert original.voided_at is None


def test_correcao_manual_do_administrador_segue_a_mesma_troca():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    original = workforce.create_punch(
        scope(7, "member"),
        {"employee_id": person["id"], "occurred_at": at(8, 0, day=7), "note": None},
    )
    with pytest.raises(AppError) as denied:
        workforce.correct_punches(
            scope(7, "member"),
            {"employee_id": person["id"], "punches": [at(8, 30, day=7), at(18, 0, day=7)], "note": None},
        )
    assert denied.value.status_code == 403
    assert original.valid is True
    corrected = workforce.correct_punches(
        admin(),
        {"employee_id": person["id"], "punches": [at(8, 30, day=7), at(18, 0, day=7)], "note": "Ajuste de gestão"},
    )
    assert corrected["origin"] == "manual"
    assert corrected["day"] == date(2026, 10, 7)
    assert [row.source for row in corrected["punches"]] == ["manual", "manual"]
    assert all(row.valid for row in corrected["punches"])
    assert original.valid is False
    assert workforce.dashboard(admin())["punches_today"] == 2
    audits = [row for row in repo.rows if isinstance(row, Audit) and row.action == "Correção de marcação"]
    assert audits[-1].new_label == "manual"


def test_nova_correcao_substitui_a_anterior_e_desfazer_volta_ao_original():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    first = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    second = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(18, 0), "note": None})
    reason = workforce.create_named(Reason, admin(), {"name": "Esquecimento", "kind": "adjustment"})
    with pytest.raises(AppError) as missing:
        workforce.correct_punches(
            admin(),
            {"employee_id": person["id"], "punches": [at(8, 10), at(18, 10)], "note": None},
        )
    assert missing.value.message == "Selecione um motivo"
    earlier = workforce.correct_punches(
        admin(),
        {"employee_id": person["id"], "punches": [at(8, 10), at(18, 10)], "reason_id": reason.id, "note": "Primeiro ajuste"},
    )
    later = workforce.correct_punches(
        admin(),
        {"employee_id": person["id"], "punches": [at(8, 20), at(18, 20)], "reason_id": reason.id, "note": "Segundo ajuste"},
    )
    assert first.valid is False and second.valid is False
    assert all(row.valid is False for row in earlier["punches"])
    assert all(row.valid is True and row.reason_id == reason.id for row in later["punches"])
    restored = workforce.restore_punches(admin(), {"employee_id": person["id"], "day": date(2026, 10, 6)})
    assert first.valid is True and first.voided_at is None
    assert second.valid is True and second.voided_at is None
    assert {row.id for row in restored["punches"]} == {first.id, second.id}
    assert all(row.valid is False for row in earlier["punches"])
    assert all(row.valid is False for row in later["punches"])
    with pytest.raises(AppError) as again:
        workforce.restore_punches(admin(), {"employee_id": person["id"], "day": date(2026, 10, 6)})
    assert again.value.message == "Não há correção para desfazer"


def test_periodo_fechado_bloqueia_ajuste_e_correcao():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    original = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(18, 0), "note": None})
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as approval:
        workforce.create_request(admin(), adjustment([at(9, 0)]))
    with pytest.raises(AppError) as correction:
        workforce.correct_punches(admin(), {"employee_id": person["id"], "punches": [at(9, 30)], "note": None})
    assert approval.value.status_code == 409
    assert correction.value.status_code == 409
    assert original.valid is True


def test_ajuste_rejeita_dia_misturado_e_horario_repetido():
    workforce, _repo = service()
    workforce.create_employee(admin(), employee_payload())
    with pytest.raises(AppError) as mixed:
        workforce.create_request(admin(), adjustment([at(8, 0), at(8, 0, day=7)]))
    with pytest.raises(AppError) as repeated:
        workforce.create_request(admin(), adjustment([at(8, 0), at(8, 0)]))
    assert mixed.value.status_code == 400
    assert repeated.value.status_code == 400


def test_gestor_aprova_a_propria_equipe_e_o_administrador_qualquer_uma():
    workforce, repo = service()
    for person_id, role in ((8, "manager"), (9, "member"), (10, "member")):
        access = Membership(person_id=person_id, tenant_id=1, role=role)
        access.id = repo.seq
        repo.seq += 1
        repo.memberships.append(access)
    leader = workforce.create_employee(admin(), employee_payload("11111111111", 8))
    mate = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    outsider = workforce.create_employee(admin(), employee_payload("33333333333", 10))
    unit = workforce.create_named(Unit, admin(), {"name": "Matriz"})
    team_a = workforce.create_named(Team, admin(), {"name": "A", "unit_id": unit.id})
    team_b = workforce.create_named(Team, admin(), {"name": "B", "unit_id": unit.id})
    for person, team in ((leader, team_a), (mate, team_a), (outsider, team_b)):
        workforce.create_vigency(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "team",
                "reference_id": team.id,
                "label": None,
                "valid_from": date(2026, 10, 1),
                "note": None,
            },
        )
    own = workforce.create_request(scope(8, "manager"), adjustment([at(8, 0)]))
    with pytest.raises(AppError) as own_decision:
        workforce.decide_request(scope(8, "manager"), own["id"], {"status": "approved", "decision_note": None})
    assert own_decision.value.status_code == 403
    mate_request = workforce.create_request(scope(9, "member"), adjustment([at(9, 0)]))
    approved = workforce.decide_request(scope(8, "manager"), mate_request["id"], {"status": "approved", "decision_note": None})
    assert approved["status"] == "approved"
    outside = workforce.create_request(scope(10, "member"), adjustment([at(10, 0)]))
    with pytest.raises(AppError) as other_team:
        workforce.decide_request(scope(8, "manager"), outside["id"], {"status": "rejected", "decision_note": None})
    assert other_team.value.status_code == 403
    decided = workforce.decide_request(admin(), outside["id"], {"status": "approved", "decision_note": None})
    assert decided["status"] == "approved"
    assert decided["decided_by_person_id"] == 7


def period(kind: str, **extra) -> dict:
    body = {
        "kind": kind,
        "reason_id": None,
        "note": None,
        "starts_on": date(2026, 10, 6),
        "ends_on": None,
        "occurred_at": None,
        "starts_at": None,
        "ends_at": None,
        "cid": None,
        "crm": None,
        "doctor_name": None,
        "photo_key": None,
        "punches": None,
    }
    body.update(extra)
    return body


def certificate(**extra) -> dict:
    body = period("certificate", cid="A00", crm="12345", doctor_name="Dra. Luz")
    body.update(extra)
    return body


def test_pedido_pendente_de_abono_nao_cria_ocorrencia():
    workforce, repo = service()
    workforce.create_employee(admin(), employee_payload())
    created = workforce.create_request(admin(), period("allowance"))
    assert created["status"] == "pending"
    assert repo.count_model(Occurrence, tenant_id=1) == 0


def test_aprovacao_de_afastamento_e_ferias_grava_origem_solicitacao():
    workforce, repo = service()
    workforce.create_employee(admin(), employee_payload())
    leave = workforce.create_request(admin(), period("leave", ends_on=date(2026, 10, 8)))
    workforce.decide_request(admin(), leave["id"], {"status": "approved", "decision_note": None})
    vacation = workforce.create_request(admin(), period("vacation"))
    workforce.decide_request(admin(), vacation["id"], {"status": "approved", "decision_note": None})
    rows = [row for row in repo.rows if isinstance(row, Occurrence)]
    assert {row.kind for row in rows} == {"leaves", "vacations"}
    assert {row.source for row in rows} == {"approved_request"}
    assert all(row.warning is None for row in rows)


def test_atestado_entra_e_avisa_quando_ha_marcacao_no_periodo():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    created = workforce.create_request(admin(), certificate())
    assert repo.count_model(Occurrence, tenant_id=1) == 0
    workforce.decide_request(admin(), created["id"], {"status": "approved", "decision_note": None})
    row = next(item for item in repo.rows if isinstance(item, Occurrence))
    assert row.source == "approved_request"
    assert row.cid == "A00" and row.crm == "12345" and row.doctor_name == "Dra. Luz"
    assert row.photo_key is None
    assert row.warning == "período abonado conflita com registro de ponto"


def test_horario_parcial_ignora_marcacao_invalida_e_fora_da_faixa():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    early = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    created = workforce.create_request(admin(), adjustment([at(18, 0)]))
    workforce.decide_request(admin(), created["id"], {"status": "approved", "decision_note": None})
    assert early.valid is False
    hours = workforce.create_request(
        admin(),
        certificate(starts_at=at(8, 0), ends_at=at(9, 0)),
    )
    workforce.decide_request(admin(), hours["id"], {"status": "approved", "decision_note": None})
    warned = [row for row in repo.rows if isinstance(row, Occurrence) and row.kind == "certificates"]
    assert warned[0].warning is None
    assert warned[0].starts_at == at(8, 0).astimezone(ZoneInfo("UTC"))


def test_ferias_recusam_horario_e_atestado_aceita_cid_vazio():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    with pytest.raises(AppError) as hours:
        workforce.create_request(admin(), period("vacation", starts_at=at(8, 0), ends_at=at(12, 0)))
    assert hours.value.status_code == 400
    assert hours.value.message == "Férias aceitam só período de dias"
    with pytest.raises(AppError) as launched:
        workforce.create_occurrence(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "vacation",
                "starts_on": date(2026, 10, 6),
                "ends_on": date(2026, 10, 6),
                "starts_at": at(8, 0),
                "ends_at": at(12, 0),
                "reason_id": None,
                "note": None,
                "cid": None,
                "crm": None,
                "doctor_name": None,
                "photo_key": None,
            },
        )
    assert launched.value.message == "Férias aceitam só período de dias"
    created = workforce.create_request(admin(), period("certificate", crm="12345", doctor_name="Dra. Luz"))
    assert created["cid"] is None
    assert created["crm"] == "12345"
    assert created["doctor_name"] == "Dra. Luz"
    assert created["photo_key"] is None


def test_atestado_exige_medico_e_rejeita_foto_de_outro_tipo():
    workforce, _repo = service()
    workforce.create_employee(admin(), employee_payload())
    with pytest.raises(AppError) as missing:
        workforce.create_request(admin(), period("certificate", cid="A00"))
    with pytest.raises(AppError) as photo:
        workforce.create_request(admin(), period("allowance", photo_key="1/certificates/foto.jpg"))
    assert missing.value.status_code == 400
    assert photo.value.status_code == 400


def test_gestor_lanca_os_quatro_na_propria_equipe():
    workforce, repo = service()
    for person_id, role in ((8, "manager"), (9, "member"), (10, "member")):
        access = Membership(person_id=person_id, tenant_id=1, role=role)
        access.id = repo.seq
        repo.seq += 1
        repo.memberships.append(access)
    leader = workforce.create_employee(admin(), employee_payload("11111111111", 8))
    mate = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    outsider = workforce.create_employee(admin(), employee_payload("33333333333", 10))
    unit = workforce.create_named(Unit, admin(), {"name": "Matriz"})
    team_a = workforce.create_named(Team, admin(), {"name": "A", "unit_id": unit.id})
    team_b = workforce.create_named(Team, admin(), {"name": "B", "unit_id": unit.id})
    for person, team in ((leader, team_a), (mate, team_a), (outsider, team_b)):
        workforce.create_vigency(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "team",
                "reference_id": team.id,
                "label": None,
                "valid_from": date(2026, 10, 1),
                "note": None,
            },
        )
    launched = workforce.create_occurrence(
        scope(8, "manager"),
        {
            "employee_id": mate["id"],
            "kind": "allowance",
            "starts_on": date(2026, 10, 6),
            "ends_on": None,
            "starts_at": None,
            "ends_at": None,
            "reason_id": None,
            "note": None,
            "cid": None,
            "crm": None,
            "doctor_name": None,
            "photo_key": None,
        },
    )
    assert launched.source == "manual"
    manual = workforce.create_occurrence(
        admin(),
        {
            "employee_id": outsider["id"],
            "kind": "vacation",
            "starts_on": date(2026, 10, 6),
            "ends_on": date(2026, 10, 10),
            "starts_at": None,
            "ends_at": None,
            "reason_id": None,
            "note": None,
            "cid": None,
            "crm": None,
            "doctor_name": None,
            "photo_key": None,
        },
    )
    assert manual.source == "manual"
    with pytest.raises(AppError) as other_team:
        workforce.create_occurrence(
            scope(8, "manager"),
            {
                "employee_id": outsider["id"],
                "kind": "leave",
                "starts_on": date(2026, 10, 6),
                "ends_on": None,
                "starts_at": None,
                "ends_at": None,
                "reason_id": None,
                "note": None,
                "cid": None,
                "crm": None,
                "doctor_name": None,
                "photo_key": None,
            },
        )
    with pytest.raises(AppError) as member:
        workforce.create_occurrence(
            scope(9, "member"),
            {
                "employee_id": mate["id"],
                "kind": "allowance",
                "starts_on": date(2026, 10, 5),
                "ends_on": None,
                "starts_at": None,
                "ends_at": None,
                "reason_id": None,
                "note": None,
                "cid": None,
                "crm": None,
                "doctor_name": None,
                "photo_key": None,
            },
        )
    assert other_team.value.status_code == 403
    assert member.value.status_code == 403


def work_journey(workforce: WorkforceService, employee_id: int, name: str = "Comercial"):
    journey = workforce.create_named(
        Journey,
        admin(),
        {
            "name": name,
            "morning_start": "08:00",
            "morning_end": "12:00",
            "afternoon_start": "13:00",
            "afternoon_end": "17:48",
            "note": None,
        },
    )
    workforce.create_vigency(
        admin(),
        {
            "employee_id": employee_id,
            "kind": "journey",
            "reference_id": journey.id,
            "label": None,
            "valid_from": date(2026, 10, 1),
            "note": None,
        },
    )
    return journey


def mark(workforce: WorkforceService, employee_id: int, day: int, *clocks: tuple[int, int]):
    person_id = workforce.get_employee(admin(), employee_id)["person_id"]
    actor = scope(person_id, "member")
    rows = []
    for hour, minute in clocks:
        rows.append(
            workforce.create_punch(
                actor,
                {"employee_id": employee_id, "occurred_at": at(hour, minute, day), "note": None},
            )
        )
    return rows


def day_result(result: dict, day: date) -> dict:
    return next(item for item in result["items"] if item["work_date"] == day)


def test_periodo_fechado_bloqueia_o_lancamento_manual():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as caught:
        workforce.create_occurrence(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "certificate",
                "starts_on": date(2026, 10, 6),
                "ends_on": None,
                "starts_at": None,
                "ends_at": None,
                "reason_id": None,
                "note": None,
                "cid": "A00",
                "crm": "12345",
                "doctor_name": "Dra. Luz",
                "photo_key": None,
            },
        )
    assert caught.value.status_code == 409


def test_apuracao_usa_so_marcacao_valida_e_ignora_pedido_pendente():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    kept = mark(workforce, person["id"], 6, (8, 0), (12, 0), (13, 0), (17, 48))
    extra = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(9, 0), "note": None})
    extra.valid = False
    workforce.create_request(admin(), adjustment([at(10, 0)]))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))
    row = result["items"][0]
    assert row["worked_minutes"] == 8 * 60 + 48
    assert row["contracted_minutes"] == 8 * 60 + 48
    assert row["overtime_minutes"] == 0
    assert row["absence"] is False
    assert row["incomplete"] is False
    assert row["first_entry_at"] == at(8, 0)
    assert row["last_exit_at"] == at(17, 48)
    assert all(item.valid for item in kept)


def test_tolerancia_perdoa_dez_minutos_e_desconta_o_atraso_inteiro():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 6, (8, 10), (12, 0), (13, 0), (17, 48))
    mark(workforce, person["id"], 7, (8, 11), (12, 0), (13, 0), (17, 48))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 7))
    forgiven = day_result(result, date(2026, 10, 6))
    late = day_result(result, date(2026, 10, 7))
    assert forgiven["delay_minutes"] == 0
    assert forgiven["worked_minutes"] == 8 * 60 + 48
    assert late["delay_minutes"] == 11
    assert late["worked_minutes"] == 8 * 60 + 48 - 11
    assert late["incomplete"] is False


def test_sair_antes_vira_horas_faltantes_e_o_excedente_vira_extra():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 6, (8, 0), (12, 0), (13, 0), (17, 18))
    mark(workforce, person["id"], 7, (8, 0), (12, 0), (13, 0), (18, 18))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 7))
    short = day_result(result, date(2026, 10, 6))
    extra = day_result(result, date(2026, 10, 7))
    assert short["shortage_minutes"] == 30
    assert short["worked_minutes"] == 8 * 60 + 18
    assert short["overtime_minutes"] == 0
    assert extra["overtime_minutes"] == 30
    assert extra["worked_minutes"] == 9 * 60 + 18
    assert extra["shortage_minutes"] == 0


def test_intervalo_menor_avisa_e_a_marcacao_permanece():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    rows = mark(workforce, person["id"], 6, (8, 0), (12, 0), (12, 40), (17, 48))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))
    assert result["items"][0]["warnings"] == ["intervalo menor do que o mínimo"]
    assert result["items"][0]["incomplete"] is False
    assert all(row.valid for row in rows)


def test_norma_manda_na_tolerancia_no_intervalo_e_no_noturno():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    norm = workforce.create_named(
        Norm,
        admin(),
        {
            "name": "CCT noturna",
            "union_name": "Sindicato",
            "kind": "convention",
            "valid_from": date(2026, 10, 1),
            "tolerance_minutes": 5,
            "minimum_interval": "00:30",
            "night_start": "21:00",
            "night_end": "05:00",
            "night_additional_percent": 50,
        },
    )
    workforce.create_vigency(
        admin(),
        {"employee_id": person["id"], "kind": "norm", "reference_id": norm.id, "label": None, "valid_from": date(2026, 10, 1), "note": None},
    )
    mark(workforce, person["id"], 6, (8, 8), (12, 0), (12, 40), (17, 48))
    workforce.create_named(Holiday, admin(), {"name": "Noite", "holiday_date": date(2026, 10, 5), "note": None})
    mark(workforce, person["id"], 5, (21, 0), (22, 0))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 5), date(2026, 10, 6))
    late = day_result(result, date(2026, 10, 6))
    night = day_result(result, date(2026, 10, 5))
    assert late["delay_minutes"] == 8
    assert late["warnings"] == []
    assert night["night_minutes"] == 60
    assert night["night_additional_minutes"] == 30


def test_feriado_trabalhado_vira_hora_extra_e_noturno_fica_no_horario():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    workforce.create_named(Holiday, admin(), {"name": "Segunda", "holiday_date": date(2026, 10, 5), "note": None})
    workforce.create_named(Holiday, admin(), {"name": "Terca", "holiday_date": date(2026, 10, 6), "note": None})
    mark(workforce, person["id"], 5, (22, 0), (23, 0))
    mark(workforce, person["id"], 6, (22, 0))
    mark(workforce, person["id"], 7, (5, 0), (12, 0))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 5), date(2026, 10, 6))
    same_day = day_result(result, date(2026, 10, 5))
    crossed = day_result(result, date(2026, 10, 6))
    assert same_day["holiday"] is True
    assert same_day["overtime_minutes"] == 60
    assert same_day["night_minutes"] == 60
    assert same_day["night_additional_minutes"] == 12
    assert same_day["absence"] is False
    assert same_day["incomplete"] is False
    assert crossed["overtime_minutes"] == 7 * 60
    assert crossed["night_minutes"] == 7 * 60
    assert crossed["night_additional_minutes"] == 84
    assert crossed["incomplete"] is False
    morning = workforce.calculations(admin(), person["id"], date(2026, 10, 7), date(2026, 10, 7))
    assert morning["items"][0]["worked_minutes"] == 0


def test_abono_aprovado_tira_a_falta_e_o_pendente_nao():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    before = workforce.calculations(admin(), person["id"], date(2026, 10, 5), date(2026, 10, 6))
    assert day_result(before, date(2026, 10, 6))["absence"] is True
    pending = workforce.create_request(admin(), period("allowance"))
    waiting = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))
    assert waiting["items"][0]["absence"] is True
    workforce.decide_request(admin(), pending["id"], {"status": "approved", "decision_note": None})
    workforce.create_occurrence(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "allowance",
            "starts_on": date(2026, 10, 7),
            "ends_on": None,
            "starts_at": at(8, 0, 7),
            "ends_at": at(9, 0, 7),
            "reason_id": None,
            "note": None,
            "cid": None,
            "crm": None,
            "doctor_name": None,
            "photo_key": None,
        },
    )
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 5), date(2026, 10, 7))
    assert day_result(result, date(2026, 10, 5))["absence"] is True
    assert day_result(result, date(2026, 10, 6))["absence"] is False
    assert day_result(result, date(2026, 10, 6))["incomplete"] is False
    assert day_result(result, date(2026, 10, 7))["absence"] is True


def test_excluir_ausencia_reabre_a_falta_e_periodo_fechado_bloqueia():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    before = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))
    assert day_result(before, date(2026, 10, 6))["absence"] is True
    created = workforce.create_occurrence(admin(), period("allowance", employee_id=person["id"]))
    excused = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))
    assert day_result(excused, date(2026, 10, 6))["absence"] is False
    workforce.delete_occurrence(admin(), created.id)
    restored = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))
    assert day_result(restored, date(2026, 10, 6))["absence"] is True
    again = workforce.create_occurrence(admin(), period("allowance", employee_id=person["id"]))
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as closed:
        workforce.delete_occurrence(admin(), again.id)
    assert closed.value.status_code == 409
    assert closed.value.message == "Período fechado"
    kept = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))
    assert day_result(kept, date(2026, 10, 6))["absence"] is False


def test_ponto_incompleto_e_as_excecoes_do_dia():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 1, (8, 0))
    mark(workforce, person["id"], 2, (8, 0))
    mark(workforce, person["id"], 3, (8, 0))
    mark(workforce, person["id"], 5, (8, 0))
    mark(workforce, person["id"], 6, (8, 0))
    mark(workforce, person["id"], 7, (8, 0))
    for kind, day in (("vacation", date(2026, 10, 1)), ("leave", date(2026, 10, 2)), ("allowance", date(2026, 10, 5))):
        workforce.create_occurrence(
            admin(),
            {
                "employee_id": person["id"],
                "kind": kind,
                "starts_on": day,
                "ends_on": None,
                "starts_at": None,
                "ends_at": None,
                "reason_id": None,
                "note": None,
                "cid": None,
                "crm": None,
                "doctor_name": None,
                "photo_key": None,
            },
        )
    workforce.create_occurrence(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "certificate",
            "starts_on": date(2026, 10, 7),
            "ends_on": None,
            "starts_at": None,
            "ends_at": None,
            "reason_id": None,
            "note": None,
            "cid": "A00",
            "crm": "12345",
            "doctor_name": "Dra. Luz",
            "photo_key": None,
        },
    )
    workforce.create_occurrence(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "certificate",
            "starts_on": date(2026, 10, 6),
            "ends_on": None,
            "starts_at": at(8, 0),
            "ends_at": at(9, 0),
            "reason_id": None,
            "note": None,
            "cid": "A00",
            "crm": "12345",
            "doctor_name": "Dra. Luz",
            "photo_key": None,
        },
    )
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 1), date(2026, 10, 7))
    assert day_result(result, date(2026, 10, 1))["incomplete"] is False
    assert day_result(result, date(2026, 10, 2))["incomplete"] is False
    assert day_result(result, date(2026, 10, 3))["incomplete"] is False
    assert day_result(result, date(2026, 10, 3))["absence"] is False
    assert day_result(result, date(2026, 10, 5))["incomplete"] is False
    assert day_result(result, date(2026, 10, 5))["absence"] is False
    opened = day_result(result, date(2026, 10, 6))
    assert opened["incomplete"] is True
    assert opened["absence"] is False
    assert "período abonado conflita com registro de ponto" in opened["warnings"]
    closed = day_result(result, date(2026, 10, 7))
    assert closed["incomplete"] is False
    assert "período abonado conflita com registro de ponto" in closed["warnings"]


def test_jornada_vigente_muda_o_previsto_do_dia():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    short = workforce.create_named(
        Journey,
        admin(),
        {
            "name": "Manha",
            "morning_start": "08:00",
            "morning_end": "12:00",
            "afternoon_start": None,
            "afternoon_end": None,
            "note": None,
        },
    )
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "journey",
            "reference_id": short.id,
            "label": None,
            "valid_from": date(2026, 10, 7),
            "note": None,
        },
    )
    mark(workforce, person["id"], 6, (8, 0), (12, 0), (13, 0), (17, 48))
    mark(workforce, person["id"], 7, (8, 0), (12, 0))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 7))
    assert day_result(result, date(2026, 10, 6))["contracted_minutes"] == 8 * 60 + 48
    assert day_result(result, date(2026, 10, 7))["contracted_minutes"] == 4 * 60
    assert day_result(result, date(2026, 10, 7))["worked_minutes"] == 4 * 60
    assert day_result(result, date(2026, 10, 7))["warnings"] == []


def test_apuracao_recusa_periodo_invertido_e_funcionario_de_outra_pessoa():
    workforce, repo = service()
    access = Membership(person_id=9, tenant_id=1, role="member")
    access.id = repo.seq
    repo.seq += 1
    repo.memberships.append(access)
    own = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    other = workforce.create_employee(admin(), employee_payload())
    with pytest.raises(AppError) as inverted:
        workforce.calculations(admin(), own["id"], date(2026, 10, 7), date(2026, 10, 6))
    with pytest.raises(AppError) as hidden:
        workforce.calculations(scope(9, "member"), other["id"], date(2026, 10, 6), date(2026, 10, 6))
    assert inverted.value.status_code == 400
    assert hidden.value.status_code == 404


def admitted(day: date, cpf: str = "12345678901", person_id: int | None = 7) -> dict:
    payload = employee_payload(cpf, person_id)
    payload["admission_date"] = day
    return payload


def test_sem_banco_excedente_e_hora_extra_e_a_falta_de_tempo_desconta():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 7)))
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 7, (8, 0), (12, 0), (13, 0), (18, 18))
    extra = workforce.calculations(admin(), person["id"], date(2026, 10, 7), date(2026, 10, 7))["items"][0]
    assert extra["overtime_minutes"] == 30
    assert extra["shortage_minutes"] == 0
    assert extra["bank_minutes"] == 0
    short = workforce.create_employee(admin(), admitted(date(2026, 10, 6), "10987654321", None))
    work_journey(workforce, short["id"], "Comercial 2")
    mark(workforce, short["id"], 6, (8, 0), (12, 0), (13, 0), (17, 18))
    missing = workforce.calculations(admin(), short["id"], date(2026, 10, 6), date(2026, 10, 6))["items"][0]
    assert missing["overtime_minutes"] == 0
    assert missing["shortage_minutes"] == 30
    assert missing["absence"] is False
    with pytest.raises(AppError) as blocked:
        workforce.create_hour_bank_entry(
            admin(),
            {"employee_id": person["id"], "kind": "credit", "minutes": 10, "entry_on": None, "note": None},
        )
    assert blocked.value.status_code == 409


def test_com_banco_o_excedente_soma_e_o_que_falta_compensa():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 6)))
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 6, (8, 0), (12, 0), (13, 0), (18, 18))
    mark(workforce, person["id"], 7, (8, 0), (12, 0), (13, 0), (17, 38))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 7))
    assert day_result(result, date(2026, 10, 6))["overtime_minutes"] == 0
    assert day_result(result, date(2026, 10, 6))["bank_minutes"] == 30
    assert day_result(result, date(2026, 10, 7))["bank_minutes"] == -10
    assert day_result(result, date(2026, 10, 7))["shortage_minutes"] == 0
    balance = workforce.hour_bank(admin(), person["id"])
    assert balance["balance_minutes"] == 20
    assert balance["credit_minutes"] == 30
    assert balance["debit_minutes"] == 10


def test_marco_de_saldo_limita_a_origem_do_banco():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 1, 5)))
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 6, (8, 0), (12, 0), (13, 0), (18, 18))
    workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": person["id"], "kind": "balance", "minutes": 100, "entry_on": date(2026, 10, 6), "note": "Marco"},
    )
    mark(workforce, person["id"], 7, (8, 0), (12, 0), (13, 0), (18, 18))
    employee = workforce._employee(admin(), person["id"])
    assert workforce._bank_calc_from(admin(), employee, date(2026, 10, 7), date(2026, 10, 7)) == date(2026, 10, 7)
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 7), date(2026, 10, 7))
    assert day_result(result, date(2026, 10, 7))["bank_minutes"] == 30
    assert result["balance_minutes"] == 130
    assert workforce.hour_bank(admin(), person["id"])["balance_minutes"] == 130
    item = next(row for row in workforce.payroll(admin(), 2026, 10)["items"] if row["employee_id"] == person["id"])
    assert item["balance_minutes"] == 130


def test_adicional_noturno_nao_entra_no_saldo():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 7)))
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    workforce.create_named(Holiday, admin(), {"name": "Hoje", "holiday_date": date(2026, 10, 7), "note": None})
    mark(workforce, person["id"], 7, (22, 0), (23, 0))
    day = workforce.calculations(admin(), person["id"], date(2026, 10, 7), date(2026, 10, 7))["items"][0]
    assert day["night_minutes"] == 60
    assert day["night_additional_minutes"] == 12
    assert day["overtime_minutes"] == 0
    assert day["bank_minutes"] == 60
    assert workforce.hour_bank(admin(), person["id"])["balance_minutes"] == 60


def past_settlement(repo, employee_id: int, minutes: int, entry_on: date, effect: str) -> HourBankEntry:
    return repo.add(
        HourBankEntry(
            tenant_id=1,
            employee_id=employee_id,
            kind="settlement",
            minutes=minutes,
            effect=effect,
            note=None,
            entry_on=entry_on,
            created_by_person_id=7,
            created_at=NOW,
        )
    )


def test_quitacao_manual_zera_o_saldo_e_a_antiga_permanece():
    workforce, repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 7)))
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 7, (8, 0), (12, 0), (13, 0), (18, 18))
    past_settlement(repo, person["id"], 10, date(2026, 10, 7), "overtime")
    assert workforce.hour_bank(admin(), person["id"])["balance_minutes"] == 20
    assert workforce.hour_bank(admin(), person["id"])["paid_overtime_minutes"] == 10
    created = workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": person["id"], "kind": "settlement", "minutes": None, "entry_on": date(2026, 10, 7), "note": None},
    )
    assert created.kind == "settlement"
    assert created.effect == "debit"
    assert created.minutes == 20
    assert workforce.hour_bank(admin(), person["id"])["balance_minutes"] == 0
    with pytest.raises(AppError) as zero:
        workforce.create_hour_bank_entry(
            admin(),
            {"employee_id": person["id"], "kind": "settlement", "minutes": None, "entry_on": date(2026, 10, 7), "note": None},
        )
    assert zero.value.status_code == 409
    assert zero.value.message == "O saldo já está zerado"
    negative = workforce.create_employee(admin(), admitted(date(2026, 10, 7), "10987654321", None))
    workforce.update_employee(admin(), negative["id"], {"hour_bank": True})
    work_journey(workforce, negative["id"], "Comercial 2")
    mark(workforce, negative["id"], 7, (8, 0), (12, 0), (13, 0), (17, 18))
    past_settlement(repo, negative["id"], 10, date(2026, 10, 7), "absence")
    balance = workforce.hour_bank(admin(), negative["id"])
    assert balance["balance_minutes"] == -20
    assert balance["discounted_absence_minutes"] == 10
    assert balance["warning"] is None


def test_lancamento_manual_e_aviso_de_expiracao():
    workforce, repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 7)))
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    oldest = workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": person["id"], "kind": "credit", "minutes": 40, "entry_on": date(2026, 4, 8), "note": None},
    )
    workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": person["id"], "kind": "credit", "minutes": 15, "entry_on": date(2026, 9, 1), "note": None},
    )
    first = workforce.hour_bank(admin(), person["id"])
    assert first["balance_minutes"] == 55
    assert first["warning"] == "Saldo irá expirar em 1 dias"
    past_settlement(repo, person["id"], 40, date(2026, 10, 7), "overtime")
    left = (date(2027, 3, 1) - date(2026, 10, 7)).days
    second = workforce.hour_bank(admin(), person["id"])
    assert second["balance_minutes"] == 15
    assert second["warning"] == f"Saldo irá expirar em {left} dias"
    workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": person["id"], "kind": "debit", "minutes": 5, "entry_on": date(2026, 10, 7), "note": None},
    )
    assert workforce.hour_bank(admin(), person["id"])["balance_minutes"] == 10
    created = workforce.hour_bank(admin(), person["id"])
    assert created["credit_minutes"] == 55
    assert created["debit_minutes"] == 5
    changed = workforce.update_hour_bank_entry(
        admin(),
        oldest.id,
        {"kind": "credit", "minutes": 40, "entry_on": date(2026, 4, 8), "note": "Ajuste"},
    )
    assert changed.note == "Ajuste"
    assert workforce.hour_bank(admin(), person["id"])["balance_minutes"] == 10
    workforce.delete_hour_bank_entry(admin(), oldest.id)
    assert workforce.hour_bank(admin(), person["id"])["balance_minutes"] == -30


def test_abono_e_ponto_incompleto_nao_movimentam_o_banco():
    workforce, _repo = service()
    excused = workforce.create_employee(admin(), admitted(date(2026, 10, 7)))
    workforce.update_employee(admin(), excused["id"], {"hour_bank": True})
    work_journey(workforce, excused["id"])
    workforce.create_occurrence(
        admin(),
        {
            "employee_id": excused["id"],
            "kind": "allowance",
            "starts_on": date(2026, 10, 7),
            "ends_on": None,
            "starts_at": None,
            "ends_at": None,
            "reason_id": None,
            "note": None,
            "cid": None,
            "crm": None,
            "doctor_name": None,
            "photo_key": None,
        },
    )
    assert workforce.hour_bank(admin(), excused["id"])["balance_minutes"] == 0
    opened = workforce.create_employee(admin(), admitted(date(2026, 10, 7), "10987654321", None))
    workforce.update_employee(admin(), opened["id"], {"hour_bank": True})
    work_journey(workforce, opened["id"], "Comercial 2")
    mark(workforce, opened["id"], 7, (8, 0))
    day = workforce.calculations(admin(), opened["id"], date(2026, 10, 7), date(2026, 10, 7))["items"][0]
    assert day["incomplete"] is True
    assert day["bank_minutes"] == 0
    assert workforce.hour_bank(admin(), opened["id"])["balance_minutes"] == 0


def test_gestor_lanca_na_equipe_e_periodo_fechado_bloqueia():
    workforce, repo = service()
    for person_id, role in ((8, "manager"), (9, "member"), (10, "member")):
        access = Membership(person_id=person_id, tenant_id=1, role=role)
        access.id = repo.seq
        repo.seq += 1
        repo.memberships.append(access)
    leader = workforce.create_employee(admin(), employee_payload("11111111111", 8))
    mate = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    outsider = workforce.create_employee(admin(), employee_payload("33333333333", 10))
    for person in (mate, outsider):
        workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    unit = workforce.create_named(Unit, admin(), {"name": "Matriz"})
    team_a = workforce.create_named(Team, admin(), {"name": "A", "unit_id": unit.id})
    team_b = workforce.create_named(Team, admin(), {"name": "B", "unit_id": unit.id})
    for person, team in ((leader, team_a), (mate, team_a), (outsider, team_b)):
        workforce.create_vigency(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "team",
                "reference_id": team.id,
                "label": None,
                "valid_from": date(2026, 10, 1),
                "note": None,
            },
        )
    launched = workforce.create_hour_bank_entry(
        scope(8, "manager"),
        {"employee_id": mate["id"], "kind": "credit", "minutes": 15, "entry_on": date(2026, 9, 15), "note": None},
    )
    assert launched.created_by_person_id == 8
    assert workforce.hour_bank(scope(9, "member"), mate["id"])["balance_minutes"] == 15
    with pytest.raises(AppError) as other_team:
        workforce.create_hour_bank_entry(
            scope(8, "manager"),
            {"employee_id": outsider["id"], "kind": "credit", "minutes": 5, "entry_on": None, "note": None},
        )
    with pytest.raises(AppError) as member:
        workforce.create_hour_bank_entry(
            scope(9, "member"),
            {"employee_id": mate["id"], "kind": "debit", "minutes": 5, "entry_on": None, "note": None},
        )
    assert other_team.value.status_code == 403
    assert member.value.status_code == 403
    with pytest.raises(AppError) as hidden:
        workforce.hour_bank(scope(9, "member"), outsider["id"])
    assert hidden.value.status_code == 404
    workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": outsider["id"], "kind": "credit", "minutes": 20, "entry_on": date(2026, 9, 15), "note": None},
    )
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as closed:
        workforce.create_hour_bank_entry(
            admin(),
            {"employee_id": outsider["id"], "kind": "credit", "minutes": 5, "entry_on": date(2026, 10, 7), "note": None},
        )
    assert closed.value.status_code == 409
    still_open = workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": outsider["id"], "kind": "credit", "minutes": 1, "entry_on": date(2026, 9, 20), "note": None},
    )
    assert still_open.kind == "credit"
    moved = workforce.update_hour_bank_entry(
        admin(),
        still_open.id,
        {"kind": "balance", "minutes": -30, "entry_on": date(2026, 9, 20), "note": None},
    )
    assert moved.kind == "balance"
    assert moved.effect == "debit"
    assert workforce.hour_bank(admin(), outsider["id"])["balance_minutes"] == -30
    with pytest.raises(AppError) as closed_edit:
        workforce.update_hour_bank_entry(
            admin(),
            still_open.id,
            {"kind": "credit", "minutes": 5, "entry_on": date(2026, 10, 7), "note": None},
        )
    assert closed_edit.value.status_code == 409
    workforce.delete_hour_bank_entry(admin(), still_open.id)


def test_pendencia_e_ponto_incompleto_impedem_o_fechamento():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    pending = workforce.create_request(admin(), period("allowance", starts_on=date(2026, 10, 5)))
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    with pytest.raises(AppError) as waiting:
        workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    assert waiting.value.status_code == 409
    assert waiting.value.message == "Há solicitação pendente no período"
    assert waiting.value.people == [person["id"]]
    workforce.decide_request(admin(), pending["id"], {"status": "rejected", "decision_note": None})
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    with pytest.raises(AppError) as odd:
        workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    assert odd.value.message == "Há ponto incompleto no período"
    assert odd.value.people == [person["id"]]
    outsider = workforce.create_employee(admin(), employee_payload("10987654321", None))
    workforce.create_punch(admin(), {"employee_id": outsider["id"], "occurred_at": at(9, 0), "note": None}, source="manual")
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(18, 0), "note": None})
    closed = workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    assert closed["status"] == "closed"
    assert closed["starts_on"] == date(2026, 10, 1)
    assert closed["ends_on"] == date(2026, 10, 31)


def test_conflito_impede_o_fechamento_e_intervalo_menor_nao():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 6, (8, 0), (12, 0), (12, 40), (17, 48))
    warned = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))["items"][0]
    assert warned["warnings"] == ["intervalo menor do que o mínimo"]
    opened = workforce.create_closing(
        admin(),
        {"starts_on": date(2026, 10, 6), "ends_on": date(2026, 10, 6), "note": None},
    )
    closed = workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    assert closed["status"] == "closed"
    other = workforce.create_employee(admin(), employee_payload("10987654321", None))
    workforce.create_punch(
        scope(other["person_id"], "member"),
        {"employee_id": other["id"], "occurred_at": at(8, 0, 5), "note": None},
    )
    workforce.create_occurrence(
        admin(),
        {
            "employee_id": other["id"],
            "kind": "allowance",
            "starts_on": date(2026, 10, 5),
            "ends_on": None,
            "starts_at": None,
            "ends_at": None,
            "reason_id": None,
            "note": None,
            "cid": None,
            "crm": None,
            "doctor_name": None,
            "photo_key": None,
        },
    )
    blocked = workforce.create_closing(
        admin(),
        {"starts_on": date(2026, 10, 5), "ends_on": date(2026, 10, 5), "note": None},
    )
    with pytest.raises(AppError) as conflict:
        workforce.update_closing(admin(), blocked["id"], {"status": "closed", "note": None})
    assert conflict.value.message == "Há conflito entre abono ou atestado e marcação no período"
    assert conflict.value.people == [other["id"]]


def test_ferias_e_fim_de_semana_nao_sao_ponto_incompleto():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0, 3), "note": None})
    weekend = workforce.create_closing(
        admin(),
        {"starts_on": date(2026, 10, 3), "ends_on": date(2026, 10, 3), "note": None},
    )
    assert workforce.update_closing(admin(), weekend["id"], {"status": "closed", "note": None})["status"] == "closed"
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0, 5), "note": None})
    workforce.create_occurrence(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "vacation",
            "starts_on": date(2026, 10, 5),
            "ends_on": None,
            "starts_at": None,
            "ends_at": None,
            "reason_id": None,
            "note": None,
            "cid": None,
            "crm": None,
            "doctor_name": None,
            "photo_key": None,
        },
    )
    holiday = workforce.create_closing(
        admin(),
        {"starts_on": date(2026, 10, 5), "ends_on": date(2026, 10, 5), "note": None},
    )
    assert workforce.update_closing(admin(), holiday["id"], {"status": "closed", "note": None})["status"] == "closed"


def test_fechamento_escolhe_as_pessoas_e_deixa_as_outras_abertas():
    workforce, _repo = service()
    first = workforce.create_employee(admin(), employee_payload())
    second = workforce.create_employee(admin(), employee_payload("10987654321", None))
    with pytest.raises(AppError) as empty:
        workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": []})
    assert empty.value.status_code == 400
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [first["id"]]})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    detail = workforce.get_closing(admin(), opened["id"])
    assert [item["employee_id"] for item in detail["people"]] == [first["id"]]
    with pytest.raises(AppError) as blocked:
        workforce.create_punch(admin(), {"employee_id": first["id"], "occurred_at": at(9, 0), "note": None})
    assert blocked.value.status_code == 409
    workforce.create_punch(admin(), {"employee_id": second["id"], "occurred_at": at(9, 0), "note": None}, source="manual")
    other = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [second["id"]]})
    assert other["id"] != opened["id"]
    with pytest.raises(AppError) as again:
        workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [first["id"]]})
    assert again.value.status_code == 409
    assert again.value.people == [first["id"]]


def test_candidatos_do_fechamento_filtram_por_nome_ou_cpf():
    workforce, _repo = service()
    first = workforce.create_employee(admin(), {**employee_payload(), "full_name": "Ana Lima"})
    second = workforce.create_employee(admin(), {**employee_payload("10987654321", None), "full_name": "Bruno Dias"})
    by_name = workforce.closing_candidates(admin(), {"year": 2026, "month": 10, "q": "bruno"})
    assert [item["id"] for item in by_name] == [second["id"]]
    by_cpf = workforce.closing_candidates(admin(), {"year": 2026, "month": 10, "q": "123.456.789-01"})
    assert [item["id"] for item in by_cpf] == [first["id"]]


def test_resultado_do_fechamento_apura_so_a_pagina():
    workforce, _repo = service()
    first = workforce.create_employee(admin(), employee_payload())
    second = workforce.create_employee(admin(), {**employee_payload("10987654321", None), "full_name": "Bruno Dias"})
    workforce.update_employee(admin(), first["id"], {"hour_bank": True})
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [first["id"], second["id"]]})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    page = workforce.get_closing(admin(), opened["id"], page=1, limit=1, part="people")
    assert page["people_total"] == 2
    assert len(page["people"]) == 1
    assert page["people"][0]["days"] == []
    assert page["banks"] == []
    other = workforce.get_closing(admin(), opened["id"], page=2, limit=1, part="people")
    assert {page["people"][0]["employee_id"], other["people"][0]["employee_id"]} == {first["id"], second["id"]}
    roster = workforce.get_closing(admin(), opened["id"], part="bank_roster")
    assert [item["employee_id"] for item in roster["banks"]] == [first["id"]]
    assert roster["banks"][0]["balance_minutes"] is None
    banks = workforce.get_closing(admin(), opened["id"], part="banks", employee_id=first["id"], page=1, limit=1)
    assert banks["people"] == []
    assert [item["employee_id"] for item in banks["banks"]] == [first["id"]]
    assert isinstance(banks["banks"][0]["balance_minutes"], int)
    sheets = workforce.get_closing(admin(), opened["id"], part="sheets")
    assert len(sheets["people"]) == 2
    assert len(sheets["people"][0]["days"]) == 31
    assert sheets["banks"] == []


def test_fechamento_permite_quitar_o_banco_e_o_cancelamento_desfaz():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": person["id"], "kind": "credit", "minutes": 60, "entry_on": date(2026, 10, 1), "note": None},
    )
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as refused:
        workforce.create_hour_bank_entry(
            admin(),
            {"employee_id": person["id"], "kind": "credit", "minutes": 10, "entry_on": date(2026, 10, 2), "note": None},
        )
    assert refused.value.status_code == 409
    detail = workforce.get_closing(admin(), opened["id"])
    assert detail["banks"][0]["balance_minutes"] == 60
    assert len(detail["people"][0]["days"]) == 31
    assert detail["people"][0]["cpf"]
    settled = workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "settlement", "minutes": None, "note": "Ajuste do período"})
    assert settled["banks"][0]["balance_minutes"] == 0
    assert settled["banks"][0]["entries"][0]["kind"] == "settlement"
    assert settled["banks"][0]["entries"][0]["balance_before_minutes"] == 60
    assert settled["banks"][0]["entries"][0]["balance_after_minutes"] == 0
    workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "credit", "minutes": 30, "note": "Ajuste do período"})
    credited = workforce.get_closing(admin(), opened["id"])
    assert credited["banks"][0]["balance_minutes"] == 90
    assert [item["kind"] for item in credited["banks"][0]["entries"]] == ["credit"]
    workforce.update_closing(admin(), opened["id"], {"status": "cancelled", "note": "Refazer"})
    assert workforce.hour_bank(admin(), person["id"])["balance_minutes"] == 60
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(9, 0), "note": None})


def test_novo_lancamento_do_fechamento_substitui_o_anterior():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "credit", "minutes": 10, "note": "Ajuste do período"})
    replaced = workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "credit", "minutes": 15, "note": "Ajuste do período"})
    assert replaced["banks"][0]["balance_minutes"] == 15
    assert [(item["kind"], item["minutes"]) for item in replaced["banks"][0]["entries"]] == [("credit", 15)]
    assert replaced["banks"][0]["entries"][0]["balance_before_minutes"] == 0
    assert replaced["banks"][0]["entries"][0]["balance_after_minutes"] == 15
    cleared = workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "settlement", "minutes": None, "note": "Ajuste do período"})
    assert cleared["banks"][0]["balance_minutes"] == 0
    assert cleared["banks"][0]["entries"] == []


def test_excluir_lancamento_do_fechamento_devolve_o_saldo_anterior():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": person["id"], "kind": "credit", "minutes": 60, "entry_on": date(2026, 10, 1), "note": None},
    )
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as missing_note:
        workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "credit", "minutes": 15, "note": " "})
    assert missing_note.value.message == "Informe a observação"
    workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "credit", "minutes": 15, "note": "Ajuste do período"})
    cleared = workforce.clear_closing_bank(admin(), opened["id"], person["id"])
    assert cleared["banks"][0]["balance_minutes"] == 60
    assert cleared["banks"][0]["entries"] == []
    with pytest.raises(AppError) as missing:
        workforce.clear_closing_bank(admin(), opened["id"], person["id"])
    assert missing.value.status_code == 404


def test_lancamento_de_saldo_deixa_o_valor_informado():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    positive = workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "balance", "minutes": 50 * 60, "note": "Ajuste do período"})
    assert positive["banks"][0]["balance_minutes"] == 50 * 60
    assert [(item["kind"], item["effect"], item["minutes"]) for item in positive["banks"][0]["entries"]] == [("balance", "credit", 50 * 60)]
    assert positive["banks"][0]["entries"][0]["balance_before_minutes"] == 0
    assert positive["banks"][0]["entries"][0]["balance_after_minutes"] == 50 * 60
    negative = workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "balance", "minutes": -50 * 60, "note": "Ajuste do período"})
    assert negative["banks"][0]["balance_minutes"] == -50 * 60
    assert [(item["kind"], item["effect"], item["minutes"]) for item in negative["banks"][0]["entries"]] == [("balance", "debit", 50 * 60)]
    zero = workforce.launch_closing_bank(admin(), opened["id"], {"employee_id": person["id"], "kind": "balance", "minutes": 0, "note": "Ajuste do período"})
    assert zero["banks"][0]["balance_minutes"] == 0
    assert len(zero["banks"][0]["entries"]) == 1


def test_quitar_o_banco_de_todos_no_fechamento():
    workforce, _repo = service()
    first = workforce.create_employee(admin(), employee_payload())
    second = workforce.create_employee(admin(), {**employee_payload("10987654321", None), "full_name": "Bruno Dias"})
    plain = workforce.create_employee(admin(), {**employee_payload("22233344455", None), "full_name": "Carla Nunes"})
    workforce.update_employee(admin(), first["id"], {"hour_bank": True})
    workforce.update_employee(admin(), second["id"], {"hour_bank": True})
    workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": first["id"], "kind": "credit", "minutes": 60, "entry_on": date(2026, 10, 1), "note": None},
    )
    workforce.create_hour_bank_entry(
        admin(),
        {"employee_id": second["id"], "kind": "debit", "minutes": 25, "entry_on": date(2026, 10, 2), "note": None},
    )
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [first["id"], second["id"], plain["id"]]})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as missing:
        workforce.settle_closing_banks(admin(), opened["id"], {"note": " "})
    assert missing.value.message == "Informe a observação"
    settled = workforce.settle_closing_banks(admin(), opened["id"], {"note": "Quitação do período"})
    banks = {item["employee_id"]: item for item in settled["banks"]}
    assert set(banks) == {first["id"], second["id"]}
    assert banks[first["id"]]["balance_minutes"] == 0
    assert banks[second["id"]]["balance_minutes"] == 0
    assert banks[first["id"]]["entries"][0]["kind"] == "settlement"
    assert banks[second["id"]]["entries"][0]["effect"] == "credit"
    again = workforce.settle_closing_banks(admin(), opened["id"], {"note": "Quitação do período"})
    assert {item["balance_minutes"] for item in again["banks"]} == {0}


def test_cancelar_e_reabrir_exigem_motivo_e_liberam_o_periodo():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as missing:
        workforce.update_closing(admin(), opened["id"], {"status": "cancelled", "note": None})
    assert missing.value.status_code == 400
    cancelled = workforce.update_closing(admin(), opened["id"], {"status": "cancelled", "note": "Erro de competência"})
    assert cancelled["status"] == "cancelled"
    fresh = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [person["id"]]})
    assert fresh["id"] != opened["id"]
    assert fresh["status"] == "open"
    with pytest.raises(AppError) as occupied:
        workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [person["id"]]})
    assert occupied.value.status_code == 409
    assert cancelled["events"][-1]["kind"] == "cancelled"
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(18, 0), "note": None})
    with pytest.raises(AppError) as bare:
        workforce.update_closing(admin(), opened["id"], {"status": "open", "note": " "})
    assert bare.value.status_code == 400
    reopened = workforce.update_closing(admin(), opened["id"], {"status": "open", "note": "Corrigir o ponto"})
    assert reopened["status"] == "open"
    assert reopened["closed_at"] is None
    assert reopened["events"][-1]["kind"] == "reopened"
    again = workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    assert again["status"] == "closed"
    with pytest.raises(AppError) as locked:
        workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(12, 0), "note": None})
    assert locked.value.status_code == 409
    workforce.update_closing(admin(), opened["id"], {"status": "open", "note": "Segunda correção"})
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(12, 0), "note": None})


def test_excluir_fechamento_aberto_ou_cancelado_tira_da_lista():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [person["id"]]})
    workforce.delete_closing(admin(), opened["id"])
    _rows, total = workforce.list_closings(admin(), 1, 20, {})
    assert total == 0
    again = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [person["id"]]})
    workforce.update_closing(admin(), again["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as kept:
        workforce.delete_closing(admin(), again["id"])
    assert kept.value.status_code == 409
    workforce.update_closing(admin(), again["id"], {"status": "cancelled", "note": "Refazer"})
    workforce.delete_closing(admin(), again["id"])
    _rows, total = workforce.list_closings(admin(), 1, 20, {})
    assert total == 0
    fresh = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None, "employee_ids": [person["id"]]})
    assert fresh["status"] == "open"


def test_gestor_fecha_intervalo_e_membro_nao():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    opened = workforce.create_closing(
        scope(8, "manager"),
        {"starts_on": date(2026, 10, 6), "ends_on": date(2026, 10, 7), "note": None},
    )
    workforce.update_closing(scope(8, "manager"), opened["id"], {"status": "closed", "note": None})
    with pytest.raises(AppError) as inside:
        workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0, 6), "note": None})
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0, 5), "note": None})
    assert inside.value.status_code == 409
    with pytest.raises(AppError) as member:
        workforce.create_closing(scope(9, "member"), {"year": 2026, "month": 9, "note": None})
    with pytest.raises(AppError) as overlap:
        workforce.create_closing(
            admin(),
            {"starts_on": date(2026, 10, 7), "ends_on": date(2026, 10, 8), "note": None},
        )
    assert member.value.status_code == 403
    assert overlap.value.status_code == 409


def test_lista_de_marcacoes_filtra_pelo_intervalo_do_dia():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0, 5), "note": None})
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0, 6), "note": None})
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(12, 0, 6), "note": None})
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0, 7), "note": None})
    day, total = workforce.list_punches(
        admin(),
        1,
        20,
        {"employee_id": person["id"], "starts_on": "2026-10-06", "ends_on": "2026-10-06"},
    )
    assert total == 2
    assert [row.occurred_at.astimezone(BR).date() for row in day] == [date(2026, 10, 6), date(2026, 10, 6)]
    with pytest.raises(AppError) as invalid:
        workforce.list_punches(admin(), 1, 20, {"starts_on": "2026-10-08", "ends_on": "2026-10-06"})
    assert invalid.value.status_code == 400
    assert invalid.value.message == "Intervalo inválido"


def test_importacao_de_afd_cria_origem_propria_e_ignora_a_que_ja_existe():
    workforce, _repo = service()
    workforce.create_employee(admin(), employee_payload())
    content = (
        "AFD\n"
        "12345678901|2026-10-06T08:00:00-03:00\n"
        "99999999999|2026-10-06T09:00:00-03:00\n"
        "12345678901|2026-10-05T08:00:00-03:00\n"
    )
    imported = workforce.import_afd(admin(), content)
    assert imported == {"created": 2, "ignored": 0, "blocked": 1}
    punches, _total = workforce.list_punches(admin(), 1, 10, {})
    assert {row.source for row in punches} == {"afd"}
    again = workforce.import_afd(admin(), content)
    assert again == {"created": 0, "ignored": 2, "blocked": 1}
    with pytest.raises(AppError) as invalid:
        workforce.import_afd(admin(), "AEJ\n")
    assert invalid.value.message == "Arquivo AFD inválido"


def test_afd_e_aej_saem_sem_fechamento():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(18, 0), "note": None})
    exported = workforce.create_fiscal_file(
        scope(8, "manager"),
        {"kind": "afd", "starts_on": date(2026, 10, 6), "ends_on": date(2026, 10, 6)},
    )
    assert exported.valid is True
    assert exported.content[9] == "1"
    assert "7" in {line[9] for line in exported.content.splitlines() if len(line) > 9}
    assert "12345678901" in exported.content or "012345678901" in exported.content
    archive = workforce.create_fiscal_file(
        admin(),
        {"kind": "aej", "starts_on": date(2026, 10, 6), "ends_on": date(2026, 10, 6)},
    )
    assert archive.content.startswith("01|")
    assert "|002\r\n" in archive.content or archive.content.splitlines()[0].endswith("002")
    assert archive.valid is True
    brought = workforce.import_afd(
        admin(),
        "AFD\n12345678901|2026-10-06T12:00:00-03:00\n12345678901|2026-10-05T08:00:00-03:00\n",
    )
    assert brought == {"created": 2, "ignored": 0, "blocked": 0}


def test_cancelar_ou_reabrir_faz_o_arquivo_deixar_de_valer():
    workforce, _repo = service()
    workforce.create_employee(admin(), employee_payload())
    september = workforce.create_fiscal_file(
        admin(),
        {"kind": "afd", "starts_on": date(2026, 9, 1), "ends_on": date(2026, 9, 30)},
    )
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 10, "note": None})
    october = workforce.create_fiscal_file(admin(), {"kind": "afd", "year": 2026, "month": 10})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "cancelled", "note": "Competência errada"})
    assert workforce.get_fiscal_file(admin(), october.id).valid is False
    assert workforce.get_fiscal_file(admin(), september.id).valid is True
    workforce.create_payroll_event(
        admin(),
        {"system_event": "worked", "external_code": "101", "time_format": "centesimal", "active": True},
    )
    fresh = workforce.create_fiscal_file(admin(), {"kind": "payroll", "year": 2026, "month": 10})
    assert fresh.valid is True
    workforce.update_closing(admin(), opened["id"], {"status": "open", "note": "Corrigir o ponto"})
    assert workforce.get_fiscal_file(admin(), fresh.id).valid is False
    with pytest.raises(AppError) as kept:
        workforce.refuse_fiscal_file_change(admin(), fresh.id)
    assert kept.value.message == "Arquivo fiscal permanece no histórico."


def test_totais_da_folha_levam_hora_extra_adicional_falta_e_saldo():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 7)))
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 7, (8, 0), (12, 0), (13, 0), (18, 18))
    workforce.update_employee(admin(), person["id"], {"hour_bank": True, "registration_number": "A10"})
    day = workforce.calculations(admin(), person["id"], date(2026, 10, 7), date(2026, 10, 7))["items"][0]
    item = workforce.payroll(admin(), 2026, 10)["items"][0]
    assert item["worked_minutes"] == day["worked_minutes"]
    assert item["overtime_minutes"] == day["overtime_minutes"]
    assert item["night_additional_minutes"] == day["night_additional_minutes"]
    assert item["shortage_minutes"] == day["shortage_minutes"]
    assert item["balance_minutes"] == workforce.hour_bank(admin(), person["id"])["balance_minutes"]
    assert item["punch_count"] == 4
    assert item["balance_minutes"] > 0
    workforce.create_payroll_event(
        admin(),
        {
            "system_event": "hour_bank_balance",
            "external_code": "BH",
            "time_format": "sexagesimal",
            "active": True,
        },
    )
    workforce.create_payroll_event(
        admin(),
        {"system_event": "worked", "external_code": "HT", "time_format": "centesimal", "active": True},
    )
    file = workforce.create_fiscal_file(admin(), {"kind": "payroll", "year": 2026, "month": 10})
    assert "A10|BH|0.30" in file.content
    assert "A10|HT|9.30" in file.content


def test_folha_sem_evento_configurado_nao_gera_arquivo():
    workforce, _repo = service()
    workforce.create_employee(admin(), admitted(date(2026, 10, 7)))
    with pytest.raises(AppError) as missing:
        workforce.create_fiscal_file(admin(), {"kind": "payroll", "year": 2026, "month": 10})
    assert missing.value.message == "Configure ao menos um evento da folha."


def test_membro_nao_gera_arquivo_fiscal():
    workforce, _repo = service()
    with pytest.raises(AppError) as member:
        workforce.enqueue_fiscal_file(scope(9, "member"), {"kind": "afd", "year": 2026, "month": 10})
    with pytest.raises(AppError) as imported:
        workforce.import_afd(scope(9, "member"), "AFD\n")
    assert member.value.status_code == 403
    assert imported.value.status_code == 403


def test_geracao_fiscal_enfileira_e_conclui():
    workforce, _repo = service()
    workforce.create_employee(admin(), admitted(date(2026, 10, 7)))
    job = workforce.enqueue_fiscal_file(admin(), {"kind": "afd", "year": 2026, "month": 10})
    assert job.status == "done"
    assert job.fiscal_file_id is not None
    file = workforce.get_fiscal_file(admin(), job.fiscal_file_id)
    assert file.valid is True
    assert file.content
    with pytest.raises(AppError) as missing:
        workforce.enqueue_fiscal_file(admin(), {"kind": "payroll", "year": 2026, "month": 10})
    assert missing.value.message == "Configure ao menos um evento da folha."


def _access(repo: Memory, person_id: int, role: str) -> None:
    access = Membership(person_id=person_id, tenant_id=1, role=role)
    access.id = repo.seq
    repo.seq += 1
    repo.memberships.append(access)


def test_solicitacao_usa_a_frase_no_sistema_e_no_email():
    workforce, repo = service()
    _access(repo, 9, "member")
    person = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    workforce.update_employee(admin(), person["id"], {"email": "ana@example.com"})
    created = workforce.create_request(scope(9, "member"), period("allowance"))
    notices, _total = workforce.list_notices(admin(), 1, 10, {})
    assert [row.body for row in notices] == ["Há uma nova solicitação para analisar."]
    assert notices[0].title == notices[0].body
    own, _total = workforce.list_notices(scope(9, "member"), 1, 10, {})
    assert own == []
    emails, _total = workforce.list_notice_emails(admin(), 1, 10, {})
    assert emails[0].body == notices[0].body
    assert emails[0].address is None
    workforce.create_notice_preference(admin(), {"kind": "request_created", "enabled": False})
    workforce.create_request(scope(9, "member"), period("allowance", starts_on=date(2026, 10, 5)))
    again, _total = workforce.list_notices(admin(), 1, 10, {})
    assert len(again) == 1
    preference = workforce.list_notice_preferences(admin(), 1, 10, {})[0][0]
    workforce.delete_notice_preference(admin(), preference.id)
    workforce.create_request(scope(9, "member"), period("allowance", starts_on=date(2026, 10, 4)))
    workforce.create_request(scope(9, "member"), period("certificate", cid="A00", crm="1234", doctor_name="Dra. Ana"))
    bodies = [row.body for row in workforce.list_notices(admin(), 1, 10, {})[0]]
    assert bodies.count("Há uma nova solicitação para analisar.") == 2
    assert "Há um atestado recebido para analisar." in bodies
    workforce.decide_request(admin(), created["id"], {"status": "approved", "decision_note": None})
    decided, _total = workforce.list_notices(scope(9, "member"), 1, 10, {})
    assert decided[0].body == "Sua solicitação foi aprovada."
    mailed, _total = workforce.list_notice_emails(scope(9, "member"), 1, 10, {})
    assert mailed[0].body == "Sua solicitação foi aprovada."
    assert mailed[0].address == "ana@example.com"


def test_canal_do_aviso_separa_sistema_e_email():
    workforce, repo = service()
    _access(repo, 9, "member")
    person = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    workforce.update_employee(admin(), person["id"], {"email": "ana@example.com"})
    saved = workforce.create_notice_preference(admin(), {"kind": "request_created", "enabled": True, "channel": "system"})
    workforce.create_request(scope(9, "member"), period("allowance"))
    notices, _total = workforce.list_notices(admin(), 1, 10, {})
    emails, _total = workforce.list_notice_emails(admin(), 1, 10, {})
    assert [row.body for row in notices] == ["Há uma nova solicitação para analisar."]
    assert emails == []
    workforce.update_notice_preference(admin(), saved.id, {"channel": "email"})
    workforce.create_request(scope(9, "member"), period("allowance", starts_on=date(2026, 10, 5)))
    notices, _total = workforce.list_notices(admin(), 1, 10, {})
    emails, _total = workforce.list_notice_emails(admin(), 1, 10, {})
    assert len(notices) == 1
    assert [row.body for row in emails] == ["Há uma nova solicitação para analisar."]
    workforce.update_notice_preference(admin(), saved.id, {"enabled": False})
    workforce.create_request(scope(9, "member"), period("allowance", starts_on=date(2026, 10, 4)))
    notices, _total = workforce.list_notices(admin(), 1, 10, {})
    emails, _total = workforce.list_notice_emails(admin(), 1, 10, {})
    assert len(notices) == 1
    assert len(emails) == 1
    with pytest.raises(AppError) as invalid:
        workforce.create_notice_preference(admin(), {"kind": "request_approved", "enabled": True, "channel": "sms"})
    assert invalid.value.status_code == 400
    assert invalid.value.message == "Canal inválido"


def test_contagem_de_avisos_nao_lidos_e_fechamento_por_funcionario():
    workforce, repo = service()
    _access(repo, 9, "member")
    first = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    second = workforce.create_employee(admin(), employee_payload("33333333333", 8))
    workforce.update_employee(admin(), first["id"], {"email": "ana@example.com"})
    workforce.create_request(scope(9, "member"), period("allowance"))
    assert workforce.count_unread_notices(admin()) == 1
    notices, _total = workforce.list_notices(admin(), 1, 10, {})
    workforce.update_notice(admin(), notices[0].id, {"read": True})
    assert workforce.count_unread_notices(admin()) == 0
    opened = workforce.create_closing(
        admin(),
        {"year": 2026, "month": 10, "note": None, "employee_ids": [second["id"]]},
    )
    workforce.update_closing(admin(), opened["id"], {"status": "closed"})
    mine, mine_total = workforce.list_closings(admin(), 1, 20, {"status": "closed", "employee_id": second["id"]})
    other, other_total = workforce.list_closings(admin(), 1, 20, {"status": "closed", "employee_id": first["id"]})
    assert mine_total == 1
    assert mine[0]["id"] == opened["id"]
    assert other_total == 0


def test_envio_diario_de_ponto_fechamento_trial_e_plano():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    workforce.create_closing(
        admin(),
        {"starts_on": date(2026, 10, 6), "ends_on": date(2026, 10, 10), "note": None},
    )
    repo.tenant.trial_ends_at = datetime(2026, 10, 10, 12, 0, tzinfo=BR)
    first = workforce.dispatch_notices(admin())
    bodies = {row.kind: row.body for row in workforce.list_notices(admin(), 1, 20, {})[0]}
    assert bodies["incomplete_punch"] == "Há um dia com quantidade ímpar de marcações."
    assert bodies["closing_pending"] == "Há pendência impedindo o fechamento."
    assert bodies["closing_soon"] == "O fechamento do período ocorre em 3 dias."
    assert bodies["trial_ending"] == "O período de teste termina em 3 dias. Contrate um plano."
    assert first["created"] == 4
    for row in workforce.list_notice_emails(admin(), 1, 20, {})[0]:
        assert row.body == bodies[row.kind]
    second = workforce.dispatch_notices(admin())
    assert second["created"] == 0
    far = service()[0]
    far.create_employee(admin(), employee_payload())
    far_repo_notices = far.dispatch_notices(admin())
    assert far_repo_notices["created"] == 0
    with pytest.raises(AppError) as member:
        workforce.dispatch_notices(scope(9, "member"))
    assert member.value.status_code == 403


def test_limite_proximo_e_limite_atingido_usam_a_frase():
    workforce, _repo = service(capacity=7)
    for index in range(6):
        workforce.create_employee(admin(), employee_payload(str(10000000000 + index), None))
    near = [row for row in workforce.list_notices(admin(), 1, 10, {})[0] if row.kind == "plan_limit_near"]
    assert near[0].body == "A capacidade de funcionários está próxima do limite."
    assert near[0].title == near[0].body
    workforce.create_employee(admin(), employee_payload("10000000006", None))
    reached = [row for row in workforce.list_notices(admin(), 1, 10, {})[0] if row.kind == "plan_limit"]
    assert reached[0].body == "A capacidade de funcionários foi atingida."
    emailed = [row for row in workforce.list_notice_emails(admin(), 1, 10, {})[0] if row.kind == "plan_limit"]
    assert emailed[0].body == reached[0].body


def test_fim_do_trial_pede_plano_e_a_cobranca_e_mensal():
    workforce, repo = service()
    workforce.assert_usable(admin())
    repo.tenant.trial_ends_at = datetime(2026, 10, 6, 12, 0, tzinfo=BR)
    with pytest.raises(AppError) as ended:
        workforce.assert_usable(admin())
    assert ended.value.message == "Contrate um plano."
    with pytest.raises(AppError) as member:
        workforce.create_subscription(scope(9, "member"), {"capacity": 10, "payment_method": "pix"})
    with pytest.raises(AppError) as block:
        workforce.create_subscription(admin(), {"capacity": 15, "payment_method": "pix"})
    assert member.value.status_code == 403
    assert block.value.status_code == 400
    hired = workforce.create_subscription(admin(), {"capacity": 10, "payment_method": "pix"})
    assert hired["price_cents"] == 500
    assert hired["monthly_amount_cents"] == 5000
    assert hired["status"] == "active"
    workforce.assert_usable(admin())
    charge = workforce.list_charges(admin(), 1, 10, {})[0][0]
    assert charge.amount_cents == 5000
    assert charge.kind == "monthly"
    with pytest.raises(AppError) as again:
        workforce.create_subscription(admin(), {"capacity": 20, "payment_method": "boleto"})
    assert again.value.status_code == 409
    paid = workforce.pay_charge(admin(), charge.id, {"paid": True})
    assert paid.status == "paid"
    with pytest.raises(AppError) as twice:
        workforce.pay_charge(admin(), charge.id, {"paid": True})
    assert twice.value.status_code == 409


def test_upgrade_cobra_pro_rata_e_downgrade_muda_o_valor_no_mes_seguinte():
    workforce, repo = service()
    hired = workforce.create_subscription(admin(), {"capacity": 20, "payment_method": "credit"})
    reduced = workforce.update_subscription(admin(), hired["id"], {"capacity": 10})
    assert reduced["monthly_amount_cents"] == 5000
    assert repo.tenant.employee_capacity == 10
    kept = [row for row in workforce.list_charges(admin(), 1, 10, {})[0] if row.kind == "monthly"]
    assert kept[0].amount_cents == 10000
    current = repo.subscription_for(1)
    current.period_start = date(2026, 10, 1)
    current.period_end = date(2026, 10, 31)
    upgraded = workforce.update_subscription(admin(), hired["id"], {"capacity": 20})
    extra = [row for row in workforce.list_charges(admin(), 1, 10, {})[0] if row.kind == "upgrade"]
    assert extra[0].amount_cents == 4000
    assert upgraded["capacity"] == 20
    for index in range(15):
        workforce.create_employee(admin(), employee_payload(str(20000000000 + index), None))
    with pytest.raises(AppError) as crowded:
        workforce.update_subscription(admin(), hired["id"], {"capacity": 10})
    assert crowded.value.message == "A nova capacidade não cabe nos funcionários contabilizados"


def test_inadimplencia_avisa_e_bloqueia_em_7_dias():
    workforce, repo = service()
    hired = workforce.create_subscription(admin(), {"capacity": 10, "payment_method": "debit"})
    charge = workforce.list_charges(admin(), 1, 10, {})[0][0]
    charge.due_on = date(2026, 10, 6)
    warned = workforce.get_subscription(admin(), hired["id"])
    assert warned["status"] == "delinquent"
    workforce.assert_usable(admin())
    notices = [row.body for row in workforce.list_notices(admin(), 1, 10, {})[0]]
    assert "Há uma cobrança em atraso." in notices
    mailed = [row.body for row in workforce.list_notice_emails(admin(), 1, 10, {})[0]]
    assert "Há uma cobrança em atraso." in mailed
    charge.due_on = date(2026, 9, 30)
    blocked = workforce.get_subscription(admin(), hired["id"])
    assert blocked["status"] == "blocked"
    with pytest.raises(AppError) as locked:
        workforce.assert_usable(admin())
    assert locked.value.message == "O uso está bloqueado por inadimplência."
    workforce.pay_charge(admin(), charge.id, {"paid": True})
    assert workforce.get_subscription(admin(), hired["id"])["status"] == "active"
    workforce.assert_usable(admin())
    current = repo.subscription_for(1)
    current.period_end = TODAY
    renewed = workforce.get_subscription(admin(), hired["id"])
    assert renewed["period_start"] == TODAY
    assert renewed["monthly_amount_cents"] == 5000
    monthly = [row for row in workforce.list_charges(admin(), 1, 10, {})[0] if row.kind == "monthly"]
    assert len(monthly) == 2


def test_catalogo_tem_um_relatorio_por_grupo():
    workforce, _repo = service()
    page, total = workforce.report_catalog(admin(), 1, 2)
    assert total == 7
    assert [row["name"] for row in page] == ["Ponto", "Jornada"]
    rest, _total = workforce.report_catalog(admin(), 2, 2)
    assert [row["name"] for row in rest] == ["Banco de Horas", "Ocorrências"]
    with pytest.raises(AppError) as member:
        workforce.report_catalog(scope(9, "member"), 1, 10)
    assert member.value.status_code == 403
    with pytest.raises(AppError) as unknown:
        workforce.report(admin(), "folha", date(2026, 10, 7), date(2026, 10, 7), None, 1, 10)
    assert unknown.value.message == "Relatório inválido"
    with pytest.raises(AppError) as wide:
        workforce.report(admin(), "punch", date(2025, 10, 6), TODAY, None, 1, 10)
    assert wide.value.message == "O relatório aceita no máximo 366 dias"


def test_relatorios_sao_historicos_e_o_dashboard_continua_operacional():
    workforce, repo = service()
    _access(repo, 8, "manager")
    _access(repo, 9, "member")
    _access(repo, 10, "member")
    leader = workforce.create_employee(admin(), employee_payload("11111111111", 8))
    mate = workforce.create_employee(admin(), admitted(date(2026, 10, 6), "22222222222", 9))
    outsider = workforce.create_employee(admin(), admitted(date(2026, 10, 6), "33333333333", 10))
    workforce.update_employee(admin(), mate["id"], {"hour_bank": True})
    unit = workforce.create_named(Unit, admin(), {"name": "Matriz"})
    team_a = workforce.create_named(Team, admin(), {"name": "A", "unit_id": unit.id})
    team_b = workforce.create_named(Team, admin(), {"name": "B", "unit_id": unit.id})
    for person, team in ((leader, team_a), (mate, team_a), (outsider, team_b)):
        workforce.create_vigency(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "team",
                "reference_id": team.id,
                "label": None,
                "valid_from": date(2026, 10, 1),
                "note": None,
            },
        )
    work_journey(workforce, mate["id"])
    mark(workforce, mate["id"], 6, (8, 0), (12, 0), (13, 0), (18, 18))
    mark(workforce, mate["id"], 7, (8, 0), (12, 0), (13, 0), (17, 38))
    mark(workforce, outsider["id"], 6, (8, 0), (12, 0), (13, 0), (17, 48))
    workforce.create_occurrence(
        admin(),
        {
            "employee_id": mate["id"],
            "kind": "allowance",
            "starts_on": date(2026, 10, 5),
            "ends_on": None,
            "starts_at": None,
            "ends_at": None,
            "reason_id": None,
            "note": None,
            "cid": None,
            "crm": None,
            "doctor_name": None,
            "photo_key": None,
        },
    )
    workforce.create_request(scope(9, "member"), adjustment([at(9, 0, 6)]))
    workforce.create_closing(admin(), {"starts_on": date(2026, 10, 6), "ends_on": date(2026, 10, 7), "note": None})
    panel = workforce.dashboard(admin())
    assert panel["punches_today"] >= 1
    assert "items" not in panel
    start, end = date(2026, 10, 6), date(2026, 10, 7)
    punch = workforce.report(admin(), "punch", start, end, mate["id"], 1, 1)
    assert punch["name"] == "Ponto"
    assert punch["total"] == 1
    assert len(punch["items"]) == 2
    assert any("hora extra 00:00" in row["detail"] or "hora extra 00:30" in row["detail"] for row in punch["items"])
    full = workforce.report(admin(), "punch", start, end, mate["id"], 1, 10)
    by_day = {row["occurred_on"]: row["detail"] for row in full["items"]}
    assert "hora extra 00:00" in by_day[date(2026, 10, 6)]
    assert "falta 00:00" in by_day[date(2026, 10, 7)]
    journey = workforce.report(admin(), "journey", date(2026, 10, 1), end, mate["id"], 1, 10)
    assert journey["items"][0]["title"] == "Comercial"
    assert "08:00-12:00; 13:00-17:48" in journey["items"][0]["detail"]
    assert "vigência 2026-10-01 a atual" in journey["items"][0]["detail"]
    balance = workforce.hour_bank(admin(), mate["id"])
    bank = workforce.report(admin(), "hour_bank", start, end, mate["id"], 1, 10)
    saldo = next(row for row in bank["items"] if row["title"] == "Saldo")
    assert f"saldo {show_duration(balance['balance_minutes'])}" in saldo["detail"]
    assert "movimento 00:20" in saldo["detail"]
    occurrence = workforce.report(admin(), "occurrence", date(2026, 10, 5), date(2026, 10, 5), mate["id"], 1, 10)
    assert occurrence["items"][0]["title"] == "Abono"
    assert occurrence["items"][0]["detail"] == "manual"
    managed = workforce.report(admin(), "management", start, end, None, 1, 10)
    titles = {row["title"] for row in managed["items"]}
    assert "Fechamento" in titles
    assert "Solicitação de correção" in titles
    assert any(row["detail"].startswith("em conferência") for row in managed["items"])
    visible = workforce.report(scope(8, "manager"), "punch", start, end, None, 1, 50)
    seen = {row["employee_id"] for row in visible["items"]}
    assert mate["id"] in seen
    assert outsider["id"] not in seen
    with pytest.raises(AppError) as hidden:
        workforce.report(scope(8, "manager"), "punch", start, end, outsider["id"], 1, 10)
    assert hidden.value.status_code == 404
    with pytest.raises(AppError) as member:
        workforce.report(scope(9, "member"), "punch", start, end, mate["id"], 1, 10)
    assert member.value.status_code == 403


def test_administrador_nao_marca_por_outra_pessoa():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    other = workforce.create_employee(admin(), employee_payload("10987654321", None))
    own = workforce.create_punch(admin(), {"employee_id": person["id"], "occurred_at": at(8, 0), "note": None})
    assert own.source == "employee"
    with pytest.raises(AppError) as caught:
        workforce.create_punch(admin(), {"employee_id": other["id"], "occurred_at": at(8, 5), "note": None})
    assert caught.value.status_code == 403
    corrected = workforce.correct_punches(admin(), {"employee_id": other["id"], "punches": [at(9, 0)], "note": None})
    assert corrected["origin"] == "manual"
    assert corrected["punches"][0].source == "manual"


def assign_unit(workforce, employee_id: int, unit_name: str, day: date):
    unit = workforce.create_named(Unit, admin(), {"name": unit_name})
    team = workforce.create_named(Team, admin(), {"name": f"Equipe {unit_name}", "unit_id": unit.id})
    workforce.create_vigency(
        admin(),
        {
            "employee_id": employee_id,
            "kind": "team",
            "reference_id": team.id,
            "label": None,
            "valid_from": day,
            "note": None,
        },
    )
    return unit


def test_equipe_grava_empresa_e_a_troca_realinha():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    old_unit = workforce.create_named(Unit, admin(), {"name": "Antiga"})
    repo.add(
        EmployeeVigency(
            tenant_id=1,
            employee_id=person["id"],
            kind="unit",
            reference_id=old_unit.id,
            label="Antiga",
            valid_from=date(2026, 1, 1),
            valid_to=None,
            note=None,
        )
    )
    kept = workforce.get_employee(admin(), person["id"])
    assert kept["unit_label"] == "Antiga"
    with pytest.raises(AppError) as direct_unit:
        workforce.create_vigency(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "unit",
                "reference_id": old_unit.id,
                "label": None,
                "valid_from": date(2026, 10, 1),
                "note": None,
            },
        )
    assert direct_unit.value.message == "Informe a equipe. A empresa acompanha a equipe."
    unit_c = workforce.create_named(Unit, admin(), {"name": "C"})
    team_a = workforce.create_named(Team, admin(), {"name": "A", "unit_id": unit_c.id})
    unit_z = workforce.create_named(Unit, admin(), {"name": "Z"})
    team_x = workforce.create_named(Team, admin(), {"name": "X", "unit_id": unit_z.id})
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "team",
            "reference_id": team_a.id,
            "label": None,
            "valid_from": date(2026, 10, 1),
            "note": "entrada",
        },
    )
    first = workforce.get_employee(admin(), person["id"])
    assert first["team_label"] == "A"
    assert first["unit_label"] == "C"
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "team",
            "reference_id": team_x.id,
            "label": None,
            "valid_from": TODAY,
            "note": None,
        },
    )
    current = workforce.get_employee(admin(), person["id"])
    assert current["team_label"] == "X"
    assert current["unit_label"] == "Z"
    assert repo.applicable(person["id"], "team", date(2026, 10, 6)).label == "A"
    assert repo.applicable(person["id"], "unit", date(2026, 10, 6)).label == "C"
    workforce.update_named(Team, admin(), team_x.id, {"unit_id": unit_c.id})
    stayed = workforce.get_employee(admin(), person["id"])
    assert stayed["unit_label"] == "Z"
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "team",
            "reference_id": team_x.id,
            "label": None,
            "valid_from": date(2026, 10, 8),
            "note": None,
        },
    )
    assert workforce.get_employee(admin(), person["id"])["unit_label"] == "Z"
    assert repo.applicable(person["id"], "unit", date(2026, 10, 8)).label == "C"


def test_qr_e_rosto_so_marcam_quando_sao_aceitos():
    workforce, repo = service()
    _access(repo, 9, "member")
    _access(repo, 10, "member")
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 1), "22222222222", 9))
    other = workforce.create_employee(admin(), employee_payload("33333333333", 10))
    button = workforce.create_punch(
        scope(9, "member"),
        {"employee_id": person["id"], "occurred_at": at(8, 0, 6), "note": None},
    )
    assert button.source == "employee"
    assert button.channel is None

    def counted() -> int:
        _rows, total = workforce.list_punches(admin(), 1, 20, {"employee_id": person["id"]})
        return total

    with pytest.raises(AppError) as missing_registration:
        workforce.punch_code(scope(9, "member"), person["id"])
    assert missing_registration.value.message == "Informe a matrícula."
    updated = workforce.update_employee(admin(), person["id"], {"registration_number": "A1"})
    assert updated["registration_number"] == "A1"
    with pytest.raises(AppError) as duplicated:
        workforce.update_employee(admin(), other["id"], {"registration_number": "A1"})
    assert duplicated.value.message == "Matrícula já cadastrada nesta organização"
    with pytest.raises(AppError) as missing_unit:
        workforce.punch_code(scope(9, "member"), person["id"])
    assert missing_unit.value.message == "O funcionário não tem empresa vigente."
    unit = assign_unit(workforce, person["id"], "Matriz", date(2026, 10, 1))
    code = workforce.punch_code(scope(9, "member"), person["id"])
    assert code["content"] == f"{unit.id}|22222222222|A1"
    assert code["unit_name"] == "Matriz"
    workforce.update_employee(admin(), person["id"], {"clock_method": "qr"})
    qr_image = photo(b"qr")
    selfie = photo(b"selfie")
    with pytest.raises(AppError) as bad_selfie:
        workforce.punch_qr(
            scope(9, "member"),
            {
                "employee_id": person["id"],
                "occurred_at": at(9, 0, 6),
                "content": code["content"],
                "qr_image": qr_image,
                "selfie_image": base64.b64encode(b"pdf").decode(),
                "note": None,
            },
        )
    assert bad_selfie.value.message == "A selfie não foi aceita."
    assert counted() == 1
    with pytest.raises(AppError) as bad_code:
        workforce.punch_qr(
            scope(9, "member"),
            {
                "employee_id": person["id"],
                "occurred_at": at(9, 0, 6),
                "content": "99|22222222222|A1",
                "qr_image": qr_image,
                "selfie_image": selfie,
                "note": None,
            },
        )
    assert bad_code.value.message == "O QR Code não foi aceito."
    assert counted() == 1
    marked = workforce.punch_qr(
        scope(9, "member"),
        {
            "employee_id": person["id"],
            "occurred_at": at(9, 0, 6),
            "content": code["content"],
            "qr_image": qr_image,
            "selfie_image": selfie,
            "note": None,
        },
    )
    assert marked.source == "qr"
    assert marked.channel is None
    assert marked.qr_key.startswith("marcacoes/2026-10-06/")
    assert marked.selfie_key.startswith("marcacoes/2026-10-06/")
    assert marked.qr_image is None
    assert marked.selfie_image is None
    assert workforce.files.bodies[marked.qr_key].startswith(b"\xff\xd8\xff")
    assert workforce.files.bodies[marked.selfie_key].startswith(b"\xff\xd8\xff")
    workforce.update_employee(
        admin(),
        person["id"],
        {"clock_method": "face", "face_image": photo(b"ana")},
    )
    with pytest.raises(AppError) as face:
        workforce.punch_face(
            scope(9, "member"),
            {
                "employee_id": person["id"],
                "occurred_at": at(10, 0, 6),
                "image": photo(b"other"),
                "channel": "offline",
                "client_event_id": "evt-unknown",
                "note": None,
            },
        )
    assert face.value.message == "O rosto não foi reconhecido."
    assert counted() == 2
    offline = workforce.punch_face(
        scope(9, "member"),
        {
            "employee_id": person["id"],
            "occurred_at": at(10, 0, 6),
            "image": photo(b"ana"),
            "channel": "offline",
            "client_event_id": "evt-offline",
            "note": None,
        },
    )
    online = workforce.punch_face(
        scope(9, "member"),
        {
            "employee_id": person["id"],
            "occurred_at": at(11, 0, 7),
            "image": photo(b"ana"),
            "channel": "online",
            "note": None,
        },
    )
    assert offline.source == "face" and offline.channel == "offline"
    assert offline.face_key.startswith("marcacoes/2026-10-06/")
    assert online.face_key.startswith("marcacoes/2026-10-07/")
    assert offline.face_image is None
    assert online.source == "face" and online.channel == "online"
    reference = workforce.get_employee(admin(), person["id"])
    assert reference["face_key"].startswith("referencias/")
    assert reference["face_url"].startswith("https://files.example/referencias/")
    with pytest.raises(AppError) as stranger:
        workforce.punch_qr(
            admin(),
            {
                "employee_id": person["id"],
                "occurred_at": at(12, 0, 6),
                "content": code["content"],
                "qr_image": qr_image,
                "selfie_image": selfie,
                "note": None,
            },
        )
    with pytest.raises(AppError) as hidden:
        workforce.punch_code(scope(10, "member"), person["id"])
    assert stranger.value.status_code == 403
    assert hidden.value.status_code == 404
    with pytest.raises(AppError) as image:
        workforce.store_selfie(scope(9, "member"), "application/pdf", b"abc")
    assert image.value.message == "A selfie precisa ser uma imagem"
    opened = workforce.create_closing(
        admin(),
        {"starts_on": date(2026, 10, 3), "ends_on": date(2026, 10, 4), "note": None},
    )
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    before = counted()
    with pytest.raises(AppError) as closed:
        workforce.punch_face(
            scope(9, "member"),
            {
                "employee_id": person["id"],
                "occurred_at": at(8, 0, 3),
                "image": photo(b"ana"),
                "channel": "offline",
                "client_event_id": "evt-closed",
                "note": None,
            },
        )
    assert closed.value.message == "Período fechado"
    assert counted() == before


def test_listagem_filtra_o_nome_pelo_trecho_e_o_cpf_em_paginas_de_vinte():
    workforce, _repo = service()
    workforce.create_named(Job, admin(), {"name": "Ana"})
    workforce.create_named(Job, admin(), {"name": "Ana Lima"})
    by_piece, piece_total = workforce.list_named(Job, admin(), 1, 20, {"name": "ana"})
    assert piece_total == 2
    assert {row.name for row in by_piece} == {"Ana", "Ana Lima"}
    assert contains_pattern("100%") == "%100\\%%"
    assert contains_pattern("a_b") == "%a\\_b%"
    for index in range(21):
        workforce.create_named(Job, admin(), {"name": f"Cargo {index:02d}"})
    page, total = workforce.list_named(Job, admin(), 1, 20, {})
    assert total == 23
    assert len(page) == 20
    following, _total = workforce.list_named(Job, admin(), 2, 20, {})
    assert len(following) == 3
    first = workforce.create_employee(admin(), employee_payload("22222222222", 7))
    workforce.create_employee(admin(), employee_payload("33333333333", None))
    by_name, name_total = workforce.list_employees(admin(), 1, 20, {"full_name": "lima"})
    assert name_total == 2
    cargo, cargo_total = workforce.list_named(Job, admin(), 1, 20, {"name": "cargo"})
    assert cargo_total == 21
    assert len(cargo) == 20
    by_cpf, cpf_total = workforce.list_employees(admin(), 1, 20, {"cpf": "222.222.222-22"})
    assert cpf_total == 1
    assert by_cpf[0].id == first["id"]
    assert {row.id for row in by_name} >= {first["id"]}
    with pytest.raises(AppError) as bad_cpf:
        workforce.list_employees(admin(), 1, 20, {"cpf": "222"})
    assert bad_cpf.value.message == "CPF inválido"


def test_busca_de_funcionario_encontra_matricula_nome_e_cpf():
    workforce, _repo = service()
    first = workforce.create_employee(admin(), {**employee_payload("22222222222", 7), "full_name": "Ana Lima"})
    workforce.update_employee(admin(), first["id"], {"registration_number": "A1"})
    second = workforce.create_employee(admin(), {**employee_payload("33333333333", None), "full_name": "Bruno Souza"})
    workforce.update_employee(admin(), second["id"], {"registration_number": "1042"})
    by_registration, registration_total = workforce.list_employees(admin(), 1, 20, {"q": "a1"})
    assert registration_total == 1
    assert by_registration[0].id == first["id"]
    by_number, number_total = workforce.list_employees(admin(), 1, 20, {"q": "1042"})
    assert number_total == 1
    assert by_number[0].id == second["id"]
    by_cpf, cpf_total = workforce.list_employees(admin(), 1, 20, {"q": "333"})
    assert cpf_total == 1
    assert by_cpf[0].id == second["id"]
    formatted, formatted_total = workforce.list_employees(admin(), 1, 20, {"q": "222.222.222-22"})
    assert formatted_total == 1
    assert formatted[0].id == first["id"]
    by_name, name_total = workforce.list_employees(admin(), 1, 20, {"q": "lima"})
    assert name_total == 1
    assert by_name[0].id == first["id"]


def _ficha(cpf: str, email: str | None) -> dict:
    return {
        "full_name": "Ana Lima",
        "cpf": cpf,
        "email": email,
        "admission_date": date(2026, 10, 1),
        "note": None,
    }


def test_funcionario_novo_sem_email_nao_cria_pessoa():
    cpf = "52998224725"
    BOUND.pop(cpf, None)
    workforce, repo = service()
    with pytest.raises(AppError) as caught:
        workforce.create_employee(admin(), _ficha(cpf, None))
    assert caught.value.message == "Informe o e-mail"
    assert repo.count_model(Employee, tenant_id=1) == 0
    assert len(repo.memberships) == 1


def test_funcionario_novo_cria_pessoa_e_vinculo_member():
    cpf = "39053344705"
    BOUND.pop(cpf, None)
    workforce, repo = service()
    created = workforce.create_employee(admin(), _ficha(cpf, "bia@example.com"))
    assert created["person_id"] >= 100
    assert created["email"] == "bia@example.com"
    access = repo.membership(created["person_id"], 1)
    assert access is not None and access.role == "member"
    call = workforce.authenticator.upserts[0]
    assert call["password"] is None
    assert call["email"] == "bia@example.com"
    assert call["cpf"] == cpf
    assert call["redirect_url"] == settings.PUBLIC_APP_URL


def test_cpf_existente_reusa_o_vinculo_e_grava_o_email_na_ficha():
    cpf = "15350946056"
    BOUND[cpf] = 7
    workforce, repo = service()
    created = workforce.create_employee(admin(), _ficha(cpf, "ficha@example.com"))
    assert created["person_id"] == 7
    assert created["email"] == "ficha@example.com"
    assert repo.membership(7, 1).role == "admin"
    assert sum(1 for row in repo.memberships if row.person_id == 7) == 1


def test_cpf_existente_sem_vinculo_cria_member():
    cpf = "11144477735"
    BOUND[cpf] = 21
    workforce, repo = service()
    created = workforce.create_employee(admin(), _ficha(cpf, None))
    assert created["person_id"] == 21
    access = repo.membership(21, 1)
    assert access is not None and access.role == "member"


def test_pessoa_ja_ligada_recusa_sem_criar_outro_vinculo():
    first = "28625587887"
    second = "39053344716"
    BOUND[first] = 8
    BOUND[second] = 8
    workforce, repo = service()
    repo.memberships.append(Membership(person_id=8, tenant_id=1, role="manager"))
    repo.memberships[-1].id = 2
    workforce.create_employee(admin(), _ficha(first, None))
    with pytest.raises(AppError) as caught:
        workforce.create_employee(admin(), _ficha(second, "outra@example.com"))
    assert caught.value.message == "Esse acesso já está ligado a outro funcionário"
    assert sum(1 for row in repo.memberships if row.person_id == 8) == 1
    assert repo.count_model(Employee, tenant_id=1) == 1


def test_cpf_repetido_na_organizacao_nao_chama_o_autenticador_de_novo():
    cpf = "52998224725"
    BOUND[cpf] = 7
    workforce, _repo = service()
    workforce.create_employee(admin(), _ficha(cpf, None))
    assert len(workforce.authenticator.upserts) == 1
    with pytest.raises(AppError) as caught:
        workforce.create_employee(admin(), _ficha(cpf, "ana@example.com"))
    assert caught.value.message == "CPF já cadastrado nesta organização"
    assert len(workforce.authenticator.upserts) == 1


def test_edicao_nao_troca_o_person_id():
    cpf = "15350946056"
    BOUND[cpf] = 7
    workforce, _repo = service()
    created = workforce.create_employee(admin(), _ficha(cpf, None))
    updated = workforce.update_employee(
        admin(),
        created["id"],
        {"cpf": "39053344705", "person_id": 99, "full_name": "Ana Souza"},
    )
    assert updated["person_id"] == 7
    assert updated["cpf"] == "39053344705"
    assert updated["full_name"] == "Ana Souza"
    assert updated["clock_method"] == "simple"
    assert len(workforce.authenticator.upserts) == 1


def test_tipo_simples_recusa_qr_e_o_rosto():
    workforce, repo = service()
    _access(repo, 9, "member")
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 1), "22222222222", 9))
    assert person["clock_method"] == "simple"
    with pytest.raises(AppError) as qr:
        workforce.punch_qr(
            scope(9, "member"),
            {
                "employee_id": person["id"],
                "occurred_at": at(9, 0, 6),
                "content": "1|22222222222|A1",
                "qr_image": photo(),
                "selfie_image": photo(),
                "note": None,
            },
        )
    assert qr.value.message == "Este funcionário não usa esse tipo de registro."
    updated = workforce.update_employee(admin(), person["id"], {"clock_method": "face"})
    assert updated["clock_method"] == "face"
    assert updated["face_key"] is None
    with pytest.raises(AppError) as face:
        workforce.punch_face(
            scope(9, "member"),
            {
                "employee_id": person["id"],
                "occurred_at": at(9, 0, 6),
                "image": photo(b"ana"),
                "channel": "online",
                "note": None,
            },
        )
    assert face.value.message == "Este funcionário não tem foto de referência."


def test_rosto_so_entra_quando_a_comparacao_e_deste_funcionario():
    workforce, repo = service()
    _access(repo, 9, "member")
    _access(repo, 10, "member")
    person = workforce.create_employee(
        admin(),
        {**admitted(date(2026, 10, 1), "22222222222", 9), "clock_method": "face", "face_image": photo(b"ana")},
    )
    other = workforce.create_employee(
        admin(),
        {**employee_payload("33333333333", 10), "clock_method": "face", "face_image": photo(b"bia")},
    )
    downloaded, total = workforce.list_face_embeddings(scope(9, "member"), 1, 20)
    assert total == 2
    assert {item["employee_id"] for item in downloaded} == {person["id"], other["id"]}
    assert downloaded[0]["threshold"] == 0.40
    assert len(downloaded[0]["embedding"]) == 512
    with pytest.raises(AppError) as unknown:
        workforce.punch_face(
            scope(9, "member"),
            {
                "employee_id": person["id"],
                "occurred_at": at(8, 0, 6),
                "image": photo(b"other"),
                "channel": "online",
                "note": None,
            },
        )
    assert unknown.value.message == "O rosto não foi reconhecido."
    saved = workforce.punch_face(
        scope(9, "member"),
        {
            "employee_id": person["id"],
            "occurred_at": at(8, 0, 6),
            "image": photo(b"ana"),
            "channel": "offline",
            "client_event_id": "evt-1",
            "note": None,
        },
    )
    again = workforce.punch_face(
        scope(9, "member"),
        {
            "employee_id": person["id"],
            "occurred_at": at(8, 30, 6),
            "image": photo(b"ana"),
            "channel": "offline",
            "client_event_id": "evt-1",
            "note": None,
        },
    )
    assert again.id == saved.id
    _rows, punches = workforce.list_punches(admin(), 1, 20, {"employee_id": person["id"]})
    assert punches == 1
    with pytest.raises(AppError) as taken:
        workforce.punch_face(
            scope(10, "member"),
            {
                "employee_id": other["id"],
                "occurred_at": at(9, 0, 6),
                "image": photo(b"bia"),
                "channel": "offline",
                "client_event_id": "evt-1",
                "note": None,
            },
        )
    assert taken.value.status_code == 409
    with pytest.raises(AppError) as missing_event:
        workforce.punch_face(
            scope(10, "member"),
            {
                "employee_id": other["id"],
                "occurred_at": at(9, 0, 6),
                "image": photo(b"bia"),
                "channel": "offline",
                "note": None,
            },
        )
    assert missing_event.value.message == "Informe o evento do aparelho."


def test_lista_de_qr_so_traz_quem_pode_imprimir():
    workforce, repo = service()
    _access(repo, 9, "member")
    ready = workforce.create_employee(admin(), admitted(date(2026, 10, 1), "22222222222", 9))
    no_registration = workforce.create_employee(admin(), employee_payload("33333333333", 10))
    no_unit = workforce.create_employee(admin(), employee_payload("52998224725", 11))
    plain = workforce.create_employee(admin(), employee_payload("39053344705", 12))
    workforce.update_employee(admin(), ready["id"], {"clock_method": "qr", "registration_number": "A1"})
    workforce.update_employee(admin(), no_registration["id"], {"clock_method": "qr"})
    workforce.update_employee(admin(), no_unit["id"], {"clock_method": "qr", "registration_number": "B2"})
    unit = assign_unit(workforce, ready["id"], "Matriz", date(2026, 10, 1))
    cards, total = workforce.list_qr_cards(admin(), 1, 20)
    assert total == 1
    assert cards[0]["full_name"] == ready["full_name"]
    assert cards[0]["unit_name"] == "Matriz"
    assert cards[0]["content"] == f"{unit.id}|22222222222|A1"
    own, own_total = workforce.list_qr_cards(scope(9, "member"), 1, 20)
    assert own_total == 1 and own[0]["employee_id"] == ready["id"]
    hidden, hidden_total = workforce.list_qr_cards(scope(10, "member"), 1, 20)
    assert hidden_total == 0 and hidden == []
    assert plain["clock_method"] == "simple"


def test_lista_de_qr_pagina_na_consulta():
    workforce, _repo = service()
    first = workforce.create_employee(admin(), {**admitted(date(2026, 10, 1), "22222222222", None), "full_name": "Ana"})
    second = workforce.create_employee(admin(), {**admitted(date(2026, 10, 1), "33333333333", None), "full_name": "Bruno"})
    workforce.update_employee(admin(), first["id"], {"clock_method": "qr", "registration_number": "A1"})
    workforce.update_employee(admin(), second["id"], {"clock_method": "qr", "registration_number": "B2"})
    assign_unit(workforce, first["id"], "Matriz", date(2026, 10, 1))
    assign_unit(workforce, second["id"], "Filial", date(2026, 10, 1))
    page, total = workforce.list_qr_cards(admin(), 1, 1)
    assert total == 2
    assert len(page) == 1
    assert page[0]["full_name"] == "Ana"
    other, other_total = workforce.list_qr_cards(admin(), 2, 1)
    assert other_total == 2
    assert other[0]["full_name"] == "Bruno"


def test_lista_fiscal_omite_o_conteudo():
    workforce, _repo = service()
    workforce.create_employee(admin(), admitted(date(2026, 10, 7)))
    created = workforce.create_fiscal_file(admin(), {"kind": "afd", "year": 2026, "month": 10})
    assert created.content
    rows, total = workforce.list_fiscal_files(admin(), 1, 20, {})
    assert total == 1
    assert rows[0].id == created.id
    assert not hasattr(rows[0], "content") or "content" not in rows[0].__dict__


def test_operacao_em_massa_altera_o_lote_ou_nenhum():
    workforce, repo = service(1)
    first = workforce.create_employee(admin(), employee_payload("11111111111", None))
    workforce.create_vigency(
        admin(),
        {"employee_id": first["id"], "kind": "status", "reference_id": None, "label": "dismissed", "valid_from": TODAY, "note": None},
    )
    second = workforce.create_employee(admin(), employee_payload("22222222222", None))
    workforce.create_vigency(
        admin(),
        {"employee_id": second["id"], "kind": "status", "reference_id": None, "label": "dismissed", "valid_from": TODAY, "note": None},
    )
    with pytest.raises(AppError) as capacity:
        workforce.change_employees(
            admin(),
            {
                "employee_ids": [first["id"], second["id"]],
                "kind": "status",
                "label": "active",
                "reference_id": None,
                "clock_method": None,
                "valid_from": TODAY,
                "note": None,
            },
        )
    assert capacity.value.message.endswith("limite de funcionários do plano atingido")
    assert workforce.get_employee(admin(), first["id"])["situation"] == "dismissed"
    assert workforce.get_employee(admin(), second["id"])["situation"] == "dismissed"

    wide, _repo = service()
    ana = wide.create_employee(admin(), employee_payload("11111111111", None))
    bia = wide.create_employee(admin(), employee_payload("22222222222", None))
    job = wide.create_named(Job, admin(), {"name": "Auxiliar"})
    other_job = wide.create_named(Job, admin(), {"name": "Analista"})
    wide.create_vigency(
        admin(),
        {"employee_id": ana["id"], "kind": "job", "reference_id": job.id, "label": None, "valid_from": date(2026, 10, 1), "note": None},
    )
    by_job, job_total = wide.list_employees(admin(), 1, 20, {"job_id": job.id})
    assert job_total == 1 and by_job[0].id == ana["id"]
    wide.create_vigency(
        admin(),
        {"employee_id": bia["id"], "kind": "status", "reference_id": None, "label": "dismissed", "valid_from": TODAY, "note": None},
    )
    dismissed, dismissed_total = wide.list_employees(admin(), 1, 20, {"situation": "dismissed"})
    assert dismissed_total == 1 and dismissed[0].id == bia["id"]
    active, _active_total = wide.list_employees(admin(), 1, 20, {"situation": "active"})
    assert bia["id"] not in {row.id for row in active}
    status = next(
        row
        for row in _repo.rows
        if isinstance(row, EmployeeVigency) and row.employee_id == bia["id"] and row.kind == "status" and row.valid_to is None
    )
    _repo.delete(status)
    everyone, everyone_total = wide.list_employees(admin(), 1, 20, {})
    assert everyone_total == 2
    still_active, _still = wide.list_employees(admin(), 1, 20, {"situation": "active"})
    assert bia["id"] not in {row.id for row in still_active}
    unit = wide.create_named(Unit, admin(), {"name": "Z"})
    team = wide.create_named(Team, admin(), {"name": "X", "unit_id": unit.id})
    changed = wide.change_employees(
        admin(),
        {
            "employee_ids": [ana["id"], bia["id"]],
            "kind": "team",
            "reference_id": team.id,
            "label": None,
            "clock_method": None,
            "valid_from": TODAY,
            "note": None,
        },
    )
    assert changed == {"changed": 2}
    placed = wide.get_employee(admin(), ana["id"])
    assert placed["team_label"] == "X"
    assert placed["unit_label"] == "Z"
    wide.change_employees(
        admin(),
        {
            "employee_ids": [ana["id"], bia["id"]],
            "kind": "clock_method",
            "reference_id": None,
            "label": None,
            "clock_method": "face",
            "valid_from": None,
            "note": None,
        },
    )
    facial = wide.get_employee(admin(), bia["id"])
    assert facial["clock_method"] == "face"
    assert facial["face_key"] is None
    wide.create_vigency(
        admin(),
        {"employee_id": ana["id"], "kind": "job", "reference_id": job.id, "label": None, "valid_from": date(2026, 10, 10), "note": None},
    )
    with pytest.raises(AppError) as blocked:
        wide.change_employees(
            admin(),
            {
                "employee_ids": [ana["id"], bia["id"]],
                "kind": "job",
                "reference_id": other_job.id,
                "label": None,
                "clock_method": None,
                "valid_from": date(2026, 10, 6),
                "note": None,
            },
        )
    assert blocked.value.message.startswith("Ana Lima:")
    assert wide.get_employee(admin(), bia["id"])["job_label"] is None
    assert wide.get_employee(admin(), ana["id"])["job_label"] == "Auxiliar"
    with pytest.raises(AppError) as own_manager:
        wide.change_employees(
            admin(),
            {
                "employee_ids": [ana["id"], bia["id"]],
                "kind": "manager",
                "reference_id": ana["id"],
                "label": None,
                "clock_method": None,
                "valid_from": TODAY,
                "note": None,
            },
        )
    assert own_manager.value.message == "Ana Lima: o gestor precisa ser outro funcionário."
    with pytest.raises(AppError) as member:
        wide.change_employees(
            scope(9, "member"),
            {
                "employee_ids": [bia["id"]],
                "kind": "clock_method",
                "reference_id": None,
                "label": None,
                "clock_method": "simple",
                "valid_from": None,
                "note": None,
            },
        )
    assert member.value.status_code == 403


def test_folga_trabalhada_vira_hora_extra_e_dia_util_permanece():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 3, (8, 0), (12, 0), (13, 0), (17, 0))
    saturday = workforce.calculations(admin(), person["id"], date(2026, 10, 3), date(2026, 10, 3))["items"][0]
    assert saturday["absence"] is False
    assert saturday["worked_minutes"] == 8 * 60
    assert saturday["overtime_minutes"] == 8 * 60
    assert saturday["contracted_minutes"] == 0


def test_programada_comeca_no_dia_escolhido():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    days = [
        {"off": index in {1, 7}, "spans": [] if index in {1, 7} else [{"starts_at": "08:00", "ends_at": "12:00"}]}
        for index in range(1, 8)
    ]
    journey = workforce.create_named(Journey, admin(), {"name": "Revezamento", "days": days, "note": None})
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "journey",
            "reference_id": journey.id,
            "label": None,
            "valid_from": date(2026, 10, 6),
            "cycle_day": 1,
            "note": None,
        },
    )
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 7))
    assert day_result(result, date(2026, 10, 6))["absence"] is False
    assert day_result(result, date(2026, 10, 6))["contracted_minutes"] == 0
    assert day_result(result, date(2026, 10, 7))["absence"] is True
    assert day_result(result, date(2026, 10, 7))["contracted_minutes"] == 4 * 60


def test_flexivel_compara_a_duracao_e_a_tolerancia():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    journey = workforce.create_named(
        Journey,
        admin(),
        {
            "name": "Flex",
            "days": [{"off": False, "spans": [{"starts_at": "08:00", "ends_at": "12:00"}]}],
            "flexible": True,
            "note": None,
        },
    )
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "journey",
            "reference_id": journey.id,
            "label": None,
            "valid_from": date(2026, 10, 6),
            "cycle_day": 1,
            "note": None,
        },
    )
    mark(workforce, person["id"], 6, (13, 30), (17, 30))
    mark(workforce, person["id"], 7, (13, 30), (17, 50))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 7))
    inside = day_result(result, date(2026, 10, 6))
    outside = day_result(result, date(2026, 10, 7))
    assert inside["overtime_minutes"] == 0
    assert inside["shortage_minutes"] == 0
    assert outside["overtime_minutes"] == 20


def test_carga_fecha_no_ultimo_dia_e_o_feriado_sai_da_meta():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    journey = workforce.create_named(Journey, admin(), {"name": "Semana", "kind": "carga", "weekly_time": "44:00", "note": None})
    vigency = workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "journey",
            "reference_id": journey.id,
            "label": None,
            "valid_from": date(2026, 10, 7),
            "note": None,
        },
    )
    vigency.valid_to = date(2026, 10, 9)
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 5), date(2026, 10, 11))
    assert day_result(result, date(2026, 10, 7))["contracted_minutes"] == 0
    assert day_result(result, date(2026, 10, 7))["absence"] is False
    closing = day_result(result, date(2026, 10, 9))
    assert closing["contracted_minutes"] == 18 * 60 + 51
    assert closing["shortage_minutes"] == 18 * 60 + 51
    holiday = workforce.create_employee(admin(), employee_payload("10987654321", None))
    workforce.create_named(Holiday, admin(), {"name": "Segunda", "holiday_date": date(2026, 10, 5), "note": None})
    workforce.create_vigency(
        admin(),
        {
            "employee_id": holiday["id"],
            "kind": "journey",
            "reference_id": journey.id,
            "label": None,
            "valid_from": date(2026, 10, 5),
            "note": None,
        },
    )
    mark(workforce, holiday["id"], 5, (8, 0), (16, 0))
    week = workforce.calculations(admin(), holiday["id"], date(2026, 10, 5), date(2026, 10, 11))
    assert day_result(week, date(2026, 10, 5))["overtime_minutes"] == 8 * 60
    assert day_result(week, date(2026, 10, 11))["contracted_minutes"] == 37 * 60 + 43


def test_livre_nao_gera_falta_e_feriado_trabalhado_e_extra():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    journey = workforce.create_named(Journey, admin(), {"name": "Hora", "kind": "livre", "note": None})
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "journey",
            "reference_id": journey.id,
            "label": None,
            "valid_from": date(2026, 10, 1),
            "note": None,
        },
    )
    empty = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))["items"][0]
    assert empty["absence"] is False
    assert empty["overtime_minutes"] == 0
    assert empty["worked_minutes"] == 0
    workforce.create_named(Holiday, admin(), {"name": "Terca", "holiday_date": date(2026, 10, 6), "note": None})
    mark(workforce, person["id"], 6, (8, 0), (12, 0))
    worked = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))["items"][0]
    assert worked["worked_minutes"] == 4 * 60
    assert worked["overtime_minutes"] == 4 * 60
    assert worked["bank_minutes"] == 0
    assert worked["absence"] is False


def test_alterar_horario_atualiza_os_dias_em_aberto():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    journey = work_journey(workforce, person["id"])
    workforce.update_named(Journey, admin(), journey.id, {"afternoon_end": "18:00"})
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 7))
    assert day_result(result, date(2026, 10, 6))["contracted_minutes"] == 9 * 60
    assert day_result(result, date(2026, 10, 7))["contracted_minutes"] == 9 * 60


def _week(off: set[int]) -> list[dict]:
    return [
        {"off": index in off, "spans": [] if index in off else [{"starts_at": "08:00", "ends_at": "12:00"}]}
        for index in range(1, 8)
    ]


def test_periodo_fechado_guarda_a_jornada_e_o_aberto_segue_a_nova():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 9, 1)))
    journey = workforce.create_named(Journey, admin(), {"name": "Escala", "days": _week({6, 7}), "note": None})
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "journey",
            "reference_id": journey.id,
            "label": None,
            "valid_from": date(2026, 9, 24),
            "cycle_day": 5,
            "note": None,
        },
    )
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 9, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    workforce.update_named(Journey, admin(), journey.id, {"days": _week({1, 7})})
    kept = workforce.calculations(admin(), person["id"], date(2026, 9, 25), date(2026, 9, 27))
    assert day_result(kept, date(2026, 9, 25))["contracted_minutes"] == 0
    assert day_result(kept, date(2026, 9, 25))["absence"] is False
    assert day_result(kept, date(2026, 9, 27))["contracted_minutes"] == 4 * 60
    assert day_result(kept, date(2026, 9, 27))["absence"] is True
    opened_days = workforce.calculations(admin(), person["id"], date(2026, 10, 9), date(2026, 10, 11))
    assert day_result(opened_days, date(2026, 10, 9))["contracted_minutes"] == 4 * 60
    assert day_result(opened_days, date(2026, 10, 9))["absence"] is True
    assert day_result(opened_days, date(2026, 10, 11))["contracted_minutes"] == 0
    assert day_result(opened_days, date(2026, 10, 11))["absence"] is False
    workforce.update_closing(admin(), opened["id"], {"status": "open", "note": "Corrigir a escala"})
    released = workforce.calculations(admin(), person["id"], date(2026, 9, 25), date(2026, 9, 27))
    assert day_result(released, date(2026, 9, 25))["absence"] is True
    assert day_result(released, date(2026, 9, 27))["absence"] is False


def test_fechar_depois_da_edicao_grava_a_jornada_que_estava_valendo():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 9, 1)))
    journey = workforce.create_named(Journey, admin(), {"name": "Escala", "days": _week({6, 7}), "note": None})
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "journey",
            "reference_id": journey.id,
            "label": None,
            "valid_from": date(2026, 9, 24),
            "cycle_day": 5,
            "note": None,
        },
    )
    workforce.update_named(Journey, admin(), journey.id, {"days": _week({1, 7})})
    opened = workforce.create_closing(admin(), {"year": 2026, "month": 9, "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    workforce.update_named(Journey, admin(), journey.id, {"days": _week({6, 7})})
    kept = workforce.calculations(admin(), person["id"], date(2026, 9, 27), date(2026, 9, 27))
    assert day_result(kept, date(2026, 9, 27))["absence"] is False
    later = workforce.calculations(admin(), person["id"], date(2026, 10, 11), date(2026, 10, 11))
    assert day_result(later, date(2026, 10, 11))["absence"] is True


def test_turno_que_passa_da_meia_noite_fica_no_dia_que_comecou():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    journey = workforce.create_named(
        Journey,
        admin(),
        {
            "name": "Noite",
            "days": [{"off": False, "spans": [{"starts_at": "19:00", "ends_at": "07:00"}]}],
            "note": None,
        },
    )
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "journey",
            "reference_id": journey.id,
            "label": None,
            "valid_from": date(2026, 10, 6),
            "cycle_day": 1,
            "note": None,
        },
    )
    mark(workforce, person["id"], 6, (19, 0))
    mark(workforce, person["id"], 7, (7, 0))
    result = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 7))
    assert day_result(result, date(2026, 10, 6))["worked_minutes"] == 12 * 60
    assert day_result(result, date(2026, 10, 6))["overtime_minutes"] == 0
    assert day_result(result, date(2026, 10, 7))["worked_minutes"] == 0


def test_cache_de_rostos_vale_na_hora_e_nao_atravessa_outra_base():
    workforce, repo = service()
    _access(repo, 9, "member")
    person = workforce.create_employee(
        admin(),
        {**admitted(date(2026, 10, 1), "22222222222", 9), "clock_method": "face", "face_image": photo(b"ana")},
    )
    assert workforce.device_face_candidate(1, b"ana") == person["id"]
    workforce.update_employee(admin(), person["id"], {"face_image": photo(b"bia")})
    assert workforce.device_face_candidate(1, b"ana") is None
    assert workforce.device_face_candidate(1, b"bia") == person["id"]
    other, _other_repo = service()
    assert other.device_face_candidate(1, b"bia") is None


def test_aparelho_reconhece_rosto_e_qr_sem_sessao_da_pessoa():
    workforce, repo = service()
    _access(repo, 9, "member")
    _access(repo, 10, "member")
    face = workforce.create_employee(
        admin(),
        {**admitted(date(2026, 10, 1), "22222222222", 9), "clock_method": "face", "face_image": photo(b"ana")},
    )
    simple = workforce.create_employee(admin(), admitted(date(2026, 10, 1), "33333333333", 10))
    assert workforce.device_face_candidate(1, b"ana") == face["id"]
    assert workforce.device_face_candidate(1, b"bia") is None
    items, _total = workforce.device_embeddings([1], 1, 100)
    assert simple["id"] not in {item["employee_id"] for item in items}
    saved = workforce.commit_device_face(
        1,
        face["id"],
        {"occurred_at": at(8, 0, 6), "channel": "offline", "client_event_id": "evt-aparelho"},
        b"ana",
    )
    assert saved.source == "face"
    assert saved.channel == "offline"
    again = workforce.commit_device_face(
        1,
        face["id"],
        {"occurred_at": at(8, 0, 6), "channel": "offline", "client_event_id": "evt-aparelho"},
        b"other",
    )
    assert again.id == saved.id
    with pytest.raises(AppError) as refused:
        workforce.commit_device_face(
            1,
            simple["id"],
            {"occurred_at": at(8, 5, 6), "channel": "online", "client_event_id": None},
            b"ana",
        )
    assert refused.value.message == "Este funcionário não usa esse tipo de registro."
    qr = workforce.create_employee(admin(), employee_payload("52998224725", 11))
    _access(repo, 11, "member")
    workforce.update_employee(admin(), qr["id"], {"clock_method": "qr", "registration_number": "A1"})
    unit = assign_unit(workforce, qr["id"], "Matriz", date(2026, 10, 1))
    content = f"{unit.id}|52998224725|A1"
    assert workforce.device_qr_candidates(1, content) == [qr["id"]]
    marked = workforce.commit_device_qr(
        1,
        qr["id"],
        {"occurred_at": at(9, 0, 6), "content": content},
        b"qr",
        b"selfie",
    )
    assert marked.source == "qr"
    assert marked.employee_id == qr["id"]


def _absence(employee_id: int, day: date) -> dict:
    return {
        "employee_id": employee_id,
        "kind": "absence",
        "starts_on": day,
        "ends_on": None,
        "starts_at": None,
        "ends_at": None,
        "reason_id": None,
        "note": None,
        "cid": None,
        "crm": None,
        "doctor_name": None,
        "photo_key": None,
    }


def test_lancamento_de_marcacao_nao_grava():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    for kind in ("punch_entry", "adjustment"):
        with pytest.raises(AppError) as caught:
            workforce.create_occurrence(admin(), {**_absence(person["id"], date(2026, 10, 6)), "kind": kind})
        assert caught.value.status_code == 400
        assert caught.value.message == "O lançamento de marcação não existe. Corrija as marcações do dia."


def test_gestor_corrige_o_dia_e_lanca_falta_na_equipe():
    workforce, repo = service()
    for person_id, role in ((8, "manager"), (9, "member"), (10, "member")):
        access = Membership(person_id=person_id, tenant_id=1, role=role)
        access.id = repo.seq
        repo.seq += 1
        repo.memberships.append(access)
    leader = workforce.create_employee(admin(), employee_payload("11111111111", 8))
    mate = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    outsider = workforce.create_employee(admin(), employee_payload("33333333333", 10))
    unit = workforce.create_named(Unit, admin(), {"name": "Matriz"})
    team_a = workforce.create_named(Team, admin(), {"name": "A", "unit_id": unit.id})
    team_b = workforce.create_named(Team, admin(), {"name": "B", "unit_id": unit.id})
    for person, team in ((leader, team_a), (mate, team_a), (outsider, team_b)):
        workforce.create_vigency(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "team",
                "reference_id": team.id,
                "label": None,
                "valid_from": date(2026, 10, 1),
                "note": None,
            },
        )
    work_journey(workforce, mate["id"])
    corrected = workforce.correct_punches(
        scope(8, "manager"),
        {"employee_id": mate["id"], "punches": [at(8, 0), at(12, 0)], "note": None},
    )
    assert [row.source for row in corrected["punches"]] == ["manual", "manual"]
    launched = workforce.create_occurrence(scope(8, "manager"), _absence(mate["id"], date(2026, 10, 7)))
    assert launched.kind == "absences"
    assert launched.source == "manual"
    with pytest.raises(AppError) as other:
        workforce.correct_punches(
            scope(8, "manager"),
            {"employee_id": outsider["id"], "punches": [at(9, 0)], "note": None},
        )
    with pytest.raises(AppError) as member:
        workforce.create_occurrence(scope(9, "member"), _absence(mate["id"], date(2026, 10, 8)))
    assert other.value.status_code == 403
    assert member.value.status_code == 403


def test_pedido_pendente_bloqueia_correcao_e_falta():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 6, (8, 0), (12, 0))
    pending = workforce.create_request(admin(), adjustment([at(9, 0)]))
    with pytest.raises(AppError) as correction:
        workforce.correct_punches(admin(), {"employee_id": person["id"], "punches": [at(10, 0)], "note": None})
    with pytest.raises(AppError) as absence:
        workforce.create_occurrence(admin(), _absence(person["id"], date(2026, 10, 6)))
    assert correction.value.status_code == 409
    assert correction.value.message == "Há solicitação pendente cobrindo este dia"
    assert absence.value.message == correction.value.message
    workforce.decide_request(admin(), pending["id"], {"status": "rejected", "decision_note": None})
    corrected = workforce.correct_punches(admin(), {"employee_id": person["id"], "punches": [at(10, 0)], "note": None})
    assert corrected["punches"][0].source == "manual"


def test_dia_sem_jornada_leva_o_texto():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    day = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 6))["items"][0]
    assert day["warnings"] == ["Sem jornada prevista"]
    assert day["absence"] is False
    assert day["contracted_minutes"] == 0
    assert day["balance_minutes"] is None


def test_saldo_do_periodo_inclui_os_dias_anteriores():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 6)))
    workforce.update_employee(admin(), person["id"], {"hour_bank": True})
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 6, (8, 0), (12, 0), (13, 0), (18, 18))
    mark(workforce, person["id"], 7, (8, 0), (12, 0), (13, 0), (17, 38))
    later = workforce.calculations(admin(), person["id"], date(2026, 10, 7), date(2026, 10, 7))
    row = later["items"][0]
    assert row["bank_minutes"] == -10
    assert row["balance_minutes"] == 20
    assert later["balance_minutes"] == 20
    both = workforce.calculations(admin(), person["id"], date(2026, 10, 6), date(2026, 10, 7))
    assert day_result(both, date(2026, 10, 6))["balance_minutes"] == 30
    assert day_result(both, date(2026, 10, 7))["balance_minutes"] == 20
    assert both["balance_minutes"] == 20


def test_relatorio_de_marcacoes_lista_as_que_valem_e_as_que_deixaram():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    work_journey(workforce, person["id"])
    mark(workforce, person["id"], 6, (8, 0), (12, 0))
    workforce.correct_punches(admin(), {"employee_id": person["id"], "punches": [at(9, 0), at(18, 0)], "note": None})
    kept = workforce.report(admin(), "punch", date(2026, 10, 6), date(2026, 10, 6), person["id"], 1, 10)
    assert kept["name"] == "Ponto"
    listed = workforce.report(admin(), "marking", date(2026, 10, 6), date(2026, 10, 6), person["id"], 1, 10)
    assert listed["name"] == "Marcações"
    details = {row["detail"] for row in listed["items"]}
    assert "vale; manual" in details
    assert "deixou de valer; employee" in details
    assert {row["title"] for row in listed["items"]} == {"08:00", "09:00", "12:00", "18:00"}


def _value(workforce, category_id: int, name: str):
    return workforce.create_named(
        CategoryValue, admin(), {"name": name, "category_id": category_id}
    )


def _classify(workforce, employee_id: int, value_id: int, day: date):
    workforce.create_vigency(
        admin(),
        {
            "employee_id": employee_id,
            "kind": "category",
            "reference_id": value_id,
            "valid_from": day,
            "note": None,
        },
    )


def test_classificacao_guarda_um_valor_e_nao_apaga_o_historico():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    eyes = workforce.create_named(Category, admin(), {"name": "Cor dos olhos"})
    brown = _value(workforce, eyes.id, "Castanho")
    green = _value(workforce, eyes.id, "Verde")
    age = workforce.create_named(Category, admin(), {"name": "Margem de idade"})
    adult = _value(workforce, age.id, "18-59")
    with pytest.raises(AppError) as repeated:
        _value(workforce, eyes.id, "Castanho")
    assert repeated.value.status_code == 409
    _classify(workforce, person["id"], brown.id, date(2026, 10, 1))
    _classify(workforce, person["id"], adult.id, date(2026, 10, 1))
    _classify(workforce, person["id"], green.id, date(2026, 10, 6))
    current = workforce.get_employee(admin(), person["id"])
    assert {(item["name"], item["value_name"]) for item in current["categories"]} == {
        ("Cor dos olhos", "Verde"),
        ("Margem de idade", "18-59"),
    }
    with pytest.raises(AppError) as blocked_value:
        workforce.delete_named(CategoryValue, admin(), brown.id)
    assert blocked_value.value.status_code == 409
    with pytest.raises(AppError) as blocked_kind:
        workforce.delete_named(Category, admin(), eyes.id)
    assert blocked_kind.value.status_code == 409
    assert repo.get_row(Category, 1, eyes.id) is not None


def test_codigo_referencia_unico_e_busca():
    workforce, repo = service()
    first = workforce.create_named(Job, admin(), {"name": "Operador", "codigo_referencia": "OP-01"})
    assert first.codigo_referencia == "OP-01"
    with pytest.raises(AppError) as repeated:
        workforce.create_named(Job, admin(), {"name": "Outro", "codigo_referencia": "OP-01"})
    assert repeated.value.status_code == 409
    second = workforce.create_named(Job, admin(), {"name": "Auxiliar", "codigo_referencia": "  "})
    assert second.codigo_referencia is None
    third = workforce.create_named(Job, admin(), {"name": "Aprendiz", "codigo_referencia": None})
    assert third.codigo_referencia is None
    listed, total = workforce.list_named(Job, admin(), 1, 20, {"q": "OP-01"})
    assert total == 1
    assert listed[0].id == first.id
    eyes = workforce.create_named(Category, admin(), {"name": "Turno"})
    morning = workforce.create_named(
        CategoryValue, admin(), {"category_id": eyes.id, "name": "Manhã", "codigo_referencia": "T1"}
    )
    with pytest.raises(AppError) as value_repeated:
        workforce.create_named(
            CategoryValue, admin(), {"category_id": eyes.id, "name": "Tarde", "codigo_referencia": "T1"}
        )
    assert value_repeated.value.status_code == 409
    other = workforce.create_named(Category, admin(), {"name": "Setor"})
    other_value = workforce.create_named(
        CategoryValue, admin(), {"category_id": other.id, "name": "Manhã", "codigo_referencia": "T1"}
    )
    assert other_value.codigo_referencia == "T1"
    assert repo.get_row(CategoryValue, 1, morning.id).codigo_referencia == "T1"


def test_lista_filtra_por_categoria():
    workforce, _repo = service()
    first = workforce.create_employee(admin(), employee_payload("11111111111", 8))
    second = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    eyes = workforce.create_named(Category, admin(), {"name": "Cor dos olhos"})
    brown = _value(workforce, eyes.id, "Castanho")
    _classify(workforce, first["id"], brown.id, date(2026, 10, 1))
    listed, total = workforce.list_employees(admin(), 1, 20, {"category_value_id": str(brown.id)})
    assert total == 1
    assert {row.id for row in listed} == {first["id"]}


def test_lote_de_classificacao_nao_mexe_na_outra():
    workforce, repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    eyes = workforce.create_named(Category, admin(), {"name": "Cor dos olhos"})
    brown = _value(workforce, eyes.id, "Castanho")
    blue = _value(workforce, eyes.id, "Azul")
    age = workforce.create_named(Category, admin(), {"name": "Margem de idade"})
    adult = _value(workforce, age.id, "18-59")
    _classify(workforce, person["id"], brown.id, date(2026, 10, 1))
    _classify(workforce, person["id"], adult.id, date(2026, 10, 1))
    before = len([row for row in repo.rows if isinstance(row, EmployeeVigency)])
    with pytest.raises(AppError):
        workforce.change_employees(
            admin(),
            {
                "employee_ids": [person["id"], 999],
                "kind": "category",
                "reference_id": blue.id,
                "valid_from": date(2026, 10, 6),
                "note": None,
            },
        )
    assert len([row for row in repo.rows if isinstance(row, EmployeeVigency)]) == before
    workforce.change_employees(
        admin(),
        {
            "employee_ids": [person["id"]],
            "kind": "category",
            "reference_id": blue.id,
            "valid_from": date(2026, 10, 6),
            "note": None,
        },
    )
    current = workforce.get_employee(admin(), person["id"])
    assert {(item["name"], item["value_name"]) for item in current["categories"]} == {
        ("Cor dos olhos", "Azul"),
        ("Margem de idade", "18-59"),
    }


def test_relatorio_filtra_empresa_e_equipe_pela_vigencia_do_dia():
    workforce, repo = service()
    _access(repo, 9, "member")
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 1), "22222222222", 9))
    unit_a = workforce.create_named(Unit, admin(), {"name": "Matriz"})
    unit_b = workforce.create_named(Unit, admin(), {"name": "Filial"})
    team_a = workforce.create_named(Team, admin(), {"name": "A", "unit_id": unit_a.id})
    team_b = workforce.create_named(Team, admin(), {"name": "B", "unit_id": unit_b.id})
    for team, day in ((team_a, date(2026, 10, 1)), (team_b, date(2026, 10, 7))):
        workforce.create_vigency(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "team",
                "reference_id": team.id,
                "label": None,
                "valid_from": day,
                "note": None,
            },
        )
    mark(workforce, person["id"], 6, (8, 0))
    mark(workforce, person["id"], 7, (8, 0))
    start, end = date(2026, 10, 6), date(2026, 10, 7)
    only_a = workforce.report(admin(), "marking", start, end, None, 1, 10, {"team_id": str(team_a.id)})
    assert [item["occurred_on"] for item in only_a["items"]] == [date(2026, 10, 6)]
    both = workforce.report(admin(), "marking", start, end, None, 1, 10, {"team_id": f"{team_a.id},{team_b.id}"})
    assert [item["occurred_on"] for item in both["items"]] == [date(2026, 10, 6), date(2026, 10, 7)]
    filial = workforce.report(admin(), "marking", start, end, None, 1, 10, {"unit_id": str(unit_b.id)})
    assert [item["occurred_on"] for item in filial["items"]] == [date(2026, 10, 7)]
    crossed = workforce.report(
        admin(),
        "marking",
        start,
        end,
        None,
        1,
        10,
        {"unit_id": str(unit_a.id), "team_id": str(team_b.id)},
    )
    assert crossed["items"] == []
    early = workforce.report(admin(), "employees", date(2026, 10, 6), date(2026, 10, 6), None, 1, 10, {"unit_id": str(unit_a.id)})
    assert [item["full_name"] for item in early["items"]] == [person["full_name"]]
    later = workforce.report(admin(), "employees", date(2026, 10, 7), date(2026, 10, 7), None, 1, 10, {"unit_id": str(unit_a.id)})
    assert later["items"] == []
    with pytest.raises(AppError) as invalid:
        workforce.report(admin(), "marking", start, end, None, 1, 10, {"team_id": "a"})
    assert invalid.value.message == "Filtro inválido"


def test_relatorio_filtra_funcao_e_situacao_pela_vigencia_do_dia():
    workforce, repo = service()
    _access(repo, 9, "member")
    person = workforce.create_employee(admin(), admitted(date(2026, 10, 1), "22222222222", 9))
    first = workforce.create_named(Job, admin(), {"name": "Auxiliar"})
    second = workforce.create_named(Job, admin(), {"name": "Analista"})
    for job, day in ((first, date(2026, 10, 1)), (second, date(2026, 10, 7))):
        workforce.create_vigency(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "job",
                "reference_id": job.id,
                "label": None,
                "valid_from": day,
                "note": None,
            },
        )
    mark(workforce, person["id"], 6, (8, 0))
    mark(workforce, person["id"], 7, (8, 0))
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "status",
            "reference_id": None,
            "label": "dismissed",
            "valid_from": date(2026, 10, 7),
            "note": None,
        },
    )
    start, end = date(2026, 10, 6), date(2026, 10, 7)
    only_first = workforce.report(admin(), "marking", start, end, None, 1, 10, {"job_id": str(first.id)})
    assert [item["occurred_on"] for item in only_first["items"]] == [date(2026, 10, 6)]
    both = workforce.report(admin(), "marking", start, end, None, 1, 10, {"job_id": f"{first.id},{second.id}"})
    assert [item["occurred_on"] for item in both["items"]] == [date(2026, 10, 6), date(2026, 10, 7)]
    active = workforce.report(admin(), "marking", start, end, None, 1, 10, {"situation": "active"})
    assert [item["occurred_on"] for item in active["items"]] == [date(2026, 10, 6)]
    dismissed = workforce.report(admin(), "marking", start, end, None, 1, 10, {"situation": "dismissed"})
    assert [item["occurred_on"] for item in dismissed["items"]] == [date(2026, 10, 7)]
    crossed = workforce.report(
        admin(), "marking", start, end, None, 1, 10, {"job_id": str(first.id), "situation": "dismissed"}
    )
    assert crossed["items"] == []
    with pytest.raises(AppError) as invalid:
        workforce.report(admin(), "marking", start, end, None, 1, 10, {"situation": "afastado"})
    assert invalid.value.message == "Situação inválida"


def test_relatorio_de_funcionarios_mostra_o_vinculo_do_dia():
    workforce, _repo = service()
    person = workforce.create_employee(admin(), employee_payload())
    job = workforce.create_named(Job, admin(), {"name": "Auxiliar"})
    workforce.create_vigency(
        admin(),
        {
            "employee_id": person["id"],
            "kind": "job",
            "reference_id": job.id,
            "label": None,
            "valid_from": date(2026, 10, 6),
            "note": None,
        },
    )
    eyes = workforce.create_named(Category, admin(), {"name": "Cor dos olhos"})
    green = _value(workforce, eyes.id, "Verde")
    _classify(workforce, person["id"], green.id, date(2026, 10, 1))
    early = workforce.report(admin(), "employees", date(2026, 10, 5), date(2026, 10, 5), person["id"], 1, 10)
    assert early["kind"] == "employees"
    assert early["name"] == "Funcionários"
    assert "Função Não informado" in early["items"][0]["detail"]
    assert "Situação Ativo" in early["items"][0]["detail"]
    assert "Cor dos olhos" not in early["items"][0]["detail"]
    later = workforce.report(
        admin(),
        "people",
        date(2026, 10, 6),
        date(2026, 10, 6),
        None,
        1,
        10,
        {"category_value_id": str(green.id), "category_id": str(eyes.id)},
    )
    assert later["kind"] == "employees"
    assert [row["full_name"] for row in later["items"]] == [person["full_name"]]
    assert "Função Auxiliar" in later["items"][0]["detail"]
    assert "CPF 123.456.789-01" in later["items"][0]["detail"]
    with pytest.raises(AppError) as span:
        workforce.report(admin(), "employees", date(2026, 10, 1), date(2026, 10, 6), None, 1, 10)
    assert span.value.message == "O relatório de funcionários pede um dia"


def test_funcionario_pode_ter_varios_gestores():
    workforce, repo = service()
    for person_id, role in ((8, "manager"), (9, "member"), (10, "member"), (11, "member"), (12, "manager")):
        access = Membership(person_id=person_id, tenant_id=1, role=role)
        access.id = repo.seq
        repo.seq += 1
        repo.memberships.append(access)
    leader = workforce.create_employee(admin(), employee_payload("11111111111", 8))
    mate = workforce.create_employee(admin(), employee_payload("22222222222", 9))
    staff = workforce.create_employee(admin(), employee_payload("33333333333", 10))
    other = workforce.create_employee(admin(), employee_payload("44444444444", 11))
    second = workforce.create_employee(admin(), employee_payload("55555555555", 12))
    for person, name in (
        (leader, "Lia Costa"),
        (mate, "Bia Nunes"),
        (staff, "Caio Dias"),
        (other, "Davi Reis"),
        (second, "Eva Melo"),
    ):
        repo.get_row(Employee, 1, person["id"]).full_name = name
    unit = workforce.create_named(Unit, admin(), {"name": "Matriz"})
    team_a = workforce.create_named(Team, admin(), {"name": "A", "unit_id": unit.id})
    team_b = workforce.create_named(Team, admin(), {"name": "B", "unit_id": unit.id})
    for person, team in ((leader, team_a), (mate, team_a), (staff, team_b), (other, team_b)):
        workforce.create_vigency(
            admin(),
            {
                "employee_id": person["id"],
                "kind": "team",
                "reference_id": team.id,
                "label": None,
                "valid_from": date(2026, 10, 1),
                "note": None,
            },
        )
    hidden, _total = workforce.list_employees(scope(8, "manager"), 1, 20, {})
    assert staff["id"] not in {row.id for row in hidden}
    with pytest.raises(AppError) as itself:
        workforce.create_vigency(
            admin(),
            {
                "employee_id": leader["id"],
                "kind": "manager",
                "reference_id": leader["id"],
                "label": None,
                "valid_from": date(2026, 10, 1),
                "note": None,
            },
        )
    assert itself.value.message == "O gestor precisa ser outro funcionário"
    link = {
        "employee_id": staff["id"],
        "kind": "manager",
        "reference_id": leader["id"],
        "label": None,
        "valid_from": date(2026, 10, 1),
        "note": None,
    }
    first = workforce.create_vigency(admin(), link)
    again_link = dict(link)
    again_link["valid_from"] = date(2026, 10, 2)
    with pytest.raises(AppError) as again:
        workforce.create_vigency(admin(), again_link)
    assert again.value.message == "Esse gestor já está vigente"
    workforce.create_vigency(
        admin(),
        {
            "employee_id": staff["id"],
            "kind": "manager",
            "reference_id": second["id"],
            "label": None,
            "valid_from": date(2026, 10, 1),
            "note": None,
        },
    )
    current = workforce.get_employee(admin(), staff["id"])
    assert [item["name"] for item in current["managers"]] == ["Eva Melo", "Lia Costa"]
    assert current["manager_label"] == "Eva Melo, Lia Costa"
    by_leader, leader_total = workforce.list_employees(admin(), 1, 20, {"manager_id": leader["id"]})
    by_second, second_total = workforce.list_employees(admin(), 1, 20, {"manager_id": second["id"]})
    assert leader_total == 1 and [row.id for row in by_leader] == [staff["id"]]
    assert second_total == 1 and [row.id for row in by_second] == [staff["id"]]
    visible, _visible_total = workforce.list_employees(scope(8, "manager"), 1, 20, {})
    visible_ids = {row.id for row in visible}
    assert staff["id"] in visible_ids
    assert mate["id"] in visible_ids
    assert other["id"] not in visible_ids
    eva_view, _eva_total = workforce.list_employees(scope(12, "manager"), 1, 20, {})
    assert {row.id for row in eva_view} == {second["id"], staff["id"]}
    outside = workforce.create_request(scope(10, "member"), adjustment([at(10, 0)]))
    approved = workforce.decide_request(scope(8, "manager"), outside["id"], {"status": "approved", "decision_note": None})
    assert approved["status"] == "approved"
    workforce.change_employees(
        admin(),
        {
            "employee_ids": [staff["id"]],
            "kind": "manager",
            "reference_id": mate["id"],
            "label": None,
            "clock_method": None,
            "valid_from": TODAY,
            "note": None,
        },
    )
    added = workforce.get_employee(admin(), staff["id"])
    assert [item["name"] for item in added["managers"]] == ["Bia Nunes", "Eva Melo", "Lia Costa"]
    with pytest.raises(AppError) as duplicate:
        workforce.change_employees(
            admin(),
            {
                "employee_ids": [staff["id"]],
                "kind": "manager",
                "reference_id": mate["id"],
                "label": None,
                "clock_method": None,
                "valid_from": date(2026, 10, 8),
                "note": None,
            },
        )
    assert duplicate.value.message == "Caio Dias: Esse gestor já está vigente"
    workforce.update_vigency(admin(), first.id, {"end": True})
    ended = workforce.get_employee(admin(), staff["id"])
    assert [item["name"] for item in ended["managers"]] == ["Bia Nunes", "Eva Melo"]
    after, after_total = workforce.list_employees(admin(), 1, 20, {"manager_id": leader["id"]})
    assert after_total == 0 and after == []
    still, still_total = workforce.list_employees(scope(8, "manager"), 1, 20, {})
    assert staff["id"] not in {row.id for row in still}
    opened = workforce.create_closing(admin(), {"starts_on": date(2026, 10, 7), "ends_on": date(2026, 10, 7), "note": None})
    workforce.update_closing(admin(), opened["id"], {"status": "closed", "note": None})
    eva = next(item for item in ended["managers"] if item["name"] == "Eva Melo")
    with pytest.raises(AppError) as closed:
        workforce.update_vigency(admin(), eva["vigency_id"], {"end": True})
    assert closed.value.message == "Período fechado"


def test_funcionario_de_outro_tenant_nao_aparece():
    workforce, repo = service()
    other = repo.add(
        Employee(
            tenant_id=2,
            full_name="Outro",
            cpf="99999999999",
            email=None,
            person_id=None,
            admission_date=date(2026, 1, 1),
            note=None,
            hour_bank=False,
            registration_number=None,
            clock_method="simple",
            face_key=None,
        )
    )
    with pytest.raises(AppError) as missing:
        workforce.get_employee(admin(), other.id)
    assert missing.value.status_code == 404


def test_marcacao_de_outro_tenant_nao_aparece():
    workforce, repo = service()
    punch = repo.add(
        Punch(
            tenant_id=2,
            employee_id=1,
            occurred_at=NOW,
            source="manual",
            request_id=None,
            reason_id=None,
            note=None,
            valid=True,
            voided_at=None,
            channel=None,
            qr_image=None,
            selfie_image=None,
            face_image=None,
            qr_key=None,
            selfie_key=None,
            face_key=None,
            client_event_id=None,
            created_at=NOW,
        )
    )
    with pytest.raises(AppError) as missing:
        workforce.get_punch(admin(), punch.id)
    assert missing.value.status_code == 404
