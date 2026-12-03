from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

ReasonKind = Literal["adjustment", "absence", "allowance", "certificate"]
NormKind = Literal["convention", "agreement"]
RequestKind = Literal["adjustment", "allowance", "certificate", "leave", "vacation"]
RequestStatus = Literal["pending", "approved", "rejected", "cancelled"]
DecisionStatus = Literal["approved", "rejected", "cancelled"]
OccurrenceKind = Literal[
    "adjustment",
    "punch_entry",
    "absence",
    "absences",
    "certificate",
    "certificates",
    "vacation",
    "vacations",
    "allowance",
    "allowances",
    "leave",
    "leaves",
]
VigencyKind = Literal[
    "job",
    "journey",
    "category",
    "unit",
    "team",
    "norm",
    "manager",
    "status",
]


class NamedCreate(BaseModel):
    name: str = Field(min_length=1, max_length=255)
    codigo_referencia: str | None = Field(default=None, max_length=64)


class NamedUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=255)
    codigo_referencia: str | None = Field(default=None, max_length=64)


class NamedOut(BaseModel):
    id: int
    name: str
    codigo_referencia: str | None = None

    model_config = ConfigDict(from_attributes=True)


class CategoryValueCreate(BaseModel):
    category_id: int
    name: str = Field(min_length=1, max_length=255)
    codigo_referencia: str | None = Field(default=None, max_length=64)


class CategoryValueUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=255)
    codigo_referencia: str | None = Field(default=None, max_length=64)


class CategoryValueOut(BaseModel):
    id: int
    category_id: int
    name: str
    codigo_referencia: str | None = None

    model_config = ConfigDict(from_attributes=True)


class EmployeeCategoryOut(BaseModel):
    category_id: int
    name: str
    value_id: int
    value_name: str


class EmployeeManagerOut(BaseModel):
    vigency_id: int
    reference_id: int | None
    name: str


class TeamCreate(NamedCreate):
    unit_id: int


class TeamUpdate(NamedUpdate):
    unit_id: int | None = None


class TeamOut(NamedOut):
    unit_id: int


class JourneySpanIn(BaseModel):
    starts_at: str
    ends_at: str


class JourneyDayIn(BaseModel):
    off: bool = False
    spans: list[JourneySpanIn] = Field(default_factory=list)


class JourneyAnchor(BaseModel):
    employee_id: int
    cycle_day: int = Field(ge=1)


class JourneyCreate(NamedCreate):
    kind: Literal["programada", "carga", "livre"] | None = None
    morning_start: str | None = None
    morning_end: str | None = None
    afternoon_start: str | None = None
    afternoon_end: str | None = None
    days: list[JourneyDayIn] | None = None
    weekly_minutes: int | None = Field(default=None, gt=0, le=10080)
    weekly_time: str | None = None
    flexible: bool = False
    valid_from: date | None = None
    note: str | None = Field(default=None, max_length=2000)


class JourneyUpdate(NamedUpdate):
    kind: Literal["programada", "carga", "livre"] | None = None
    morning_start: str | None = None
    morning_end: str | None = None
    afternoon_start: str | None = None
    afternoon_end: str | None = None
    days: list[JourneyDayIn] | None = None
    weekly_minutes: int | None = Field(default=None, gt=0, le=10080)
    weekly_time: str | None = None
    flexible: bool | None = None
    valid_from: date | None = None
    anchors: list[JourneyAnchor] | None = None
    note: str | None = Field(default=None, max_length=2000)


class JourneySpanOut(BaseModel):
    starts_at: str
    ends_at: str


class JourneyDayOut(BaseModel):
    position: int
    off: bool
    spans: list[JourneySpanOut]


class JourneyOut(NamedOut):
    kind: str
    morning_start: str | None
    morning_end: str | None
    afternoon_start: str | None
    afternoon_end: str | None
    days: list[JourneyDayOut] = Field(default_factory=list)
    weekly_minutes: int | None = None
    flexible: bool = False
    valid_from: date | None = None
    note: str | None


class NormCreate(NamedCreate):
    union_name: str = Field(min_length=1, max_length=255)
    kind: NormKind
    valid_from: date
    valid_to: date | None = None
    tolerance_minutes: int = Field(default=10, ge=0, le=240)
    minimum_interval: str = Field(default="01:00", min_length=4, max_length=5)
    night_start: str = Field(default="22:00", min_length=5, max_length=5)
    night_end: str = Field(default="05:00", min_length=5, max_length=5)
    night_additional_percent: int = Field(default=20, ge=0, le=100)
    note: str | None = Field(default=None, max_length=2000)


class NormUpdate(NamedUpdate):
    union_name: str | None = Field(default=None, min_length=1, max_length=255)
    kind: NormKind | None = None
    valid_from: date | None = None
    valid_to: date | None = None
    tolerance_minutes: int | None = Field(default=None, ge=0, le=240)
    minimum_interval: str | None = Field(default=None, min_length=4, max_length=5)
    night_start: str | None = Field(default=None, min_length=5, max_length=5)
    night_end: str | None = Field(default=None, min_length=5, max_length=5)
    night_additional_percent: int | None = Field(default=None, ge=0, le=100)
    note: str | None = Field(default=None, max_length=2000)


class NormOut(NamedOut):
    union_name: str
    kind: str
    valid_from: date
    valid_to: date | None
    tolerance_minutes: int = 10
    minimum_interval: str = "01:00"
    night_start: str = "22:00"
    night_end: str = "05:00"
    night_additional_percent: int = 20
    note: str | None


class HolidayCreate(NamedCreate):
    holiday_date: date
    note: str | None = Field(default=None, max_length=2000)


class HolidayUpdate(NamedUpdate):
    holiday_date: date | None = None
    note: str | None = Field(default=None, max_length=2000)


class HolidayOut(NamedOut):
    holiday_date: date
    note: str | None


class ReasonCreate(NamedCreate):
    kind: ReasonKind
    active: bool = True


class ReasonUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=255)
    codigo_referencia: str | None = Field(default=None, max_length=64)
    kind: ReasonKind | None = None
    active: bool | None = None


class ReasonOut(NamedOut):
    kind: str
    active: bool


class EmployeeCreate(BaseModel):
    full_name: str = Field(min_length=1, max_length=255)
    cpf: str = Field(min_length=11, max_length=14)
    email: str | None = Field(default=None, max_length=255)
    admission_date: date
    note: str | None = Field(default=None, max_length=2000)
    hour_bank: bool = False
    registration_number: str | None = Field(default=None, max_length=32)
    clock_method: Literal["simple", "qr", "face"] = "simple"
    face_image: str | None = None


class EmployeeUpdate(BaseModel):
    full_name: str | None = Field(default=None, min_length=1, max_length=255)
    cpf: str | None = Field(default=None, min_length=11, max_length=14)
    email: str | None = Field(default=None, max_length=255)
    admission_date: date | None = None
    note: str | None = Field(default=None, max_length=2000)
    hour_bank: bool | None = None
    registration_number: str | None = Field(default=None, max_length=32)
    clock_method: Literal["simple", "qr", "face"] | None = None
    face_image: str | None = None


class EmployeeOut(BaseModel):
    id: int
    full_name: str
    cpf: str
    email: str | None
    person_id: int | None
    admission_date: date
    note: str | None
    hour_bank: bool
    registration_number: str | None
    clock_method: str
    face_key: str | None = None
    face_url: str | None = None
    situation: str | None
    job_label: str | None
    journey_label: str | None
    unit_label: str | None
    team_label: str | None
    norm_label: str | None
    manager_label: str | None
    managers: list[EmployeeManagerOut] = Field(default_factory=list)
    categories: list[EmployeeCategoryOut] = Field(default_factory=list)

    model_config = ConfigDict(from_attributes=True)


BulkKind = Literal[
    "job",
    "journey",
    "category",
    "team",
    "norm",
    "manager",
    "status",
    "clock_method",
]


class EmployeeBulkCreate(BaseModel):
    employee_ids: list[int] = Field(min_length=1)
    kind: BulkKind
    reference_id: int | None = None
    label: str | None = Field(default=None, max_length=255)
    clock_method: Literal["simple", "qr", "face"] | None = None
    valid_from: date | None = None
    cycle_day: int | None = Field(default=None, ge=1)
    note: str | None = Field(default=None, max_length=2000)


class EmployeeBulkOut(BaseModel):
    changed: int


class VigencyCreate(BaseModel):
    employee_id: int
    kind: VigencyKind
    reference_id: int | None = None
    label: str | None = Field(default=None, max_length=255)
    valid_from: date
    cycle_day: int | None = Field(default=None, ge=1)
    note: str | None = Field(default=None, max_length=2000)


class VigencyUpdate(BaseModel):
    note: str | None = Field(default=None, max_length=2000)
    end: bool = False


class VigencyOut(BaseModel):
    id: int
    employee_id: int
    kind: str
    reference_id: int | None
    category_id: int | None = None
    label: str
    valid_from: date
    valid_to: date | None
    note: str | None
    cycle_day: int | None = None

    model_config = ConfigDict(from_attributes=True)


class PunchCreate(BaseModel):
    employee_id: int
    occurred_at: datetime
    note: str | None = Field(default=None, max_length=2000)


class PunchUpdate(BaseModel):
    note: str | None = Field(default=None, max_length=2000)


class PunchOut(BaseModel):
    id: int
    employee_id: int
    occurred_at: datetime
    source: str
    request_id: int | None
    reason_id: int | None = None
    note: str | None
    valid: bool
    voided_at: datetime | None
    channel: str | None
    created_at: datetime
    qr_key: str | None = None
    selfie_key: str | None = None
    face_key: str | None = None
    qr_url: str | None = None
    selfie_url: str | None = None
    face_url: str | None = None

    model_config = ConfigDict(from_attributes=True)


class PunchCodeOut(BaseModel):
    employee_id: int
    unit_id: int
    unit_name: str
    cpf: str
    registration_number: str
    content: str


class QrCardOut(BaseModel):
    employee_id: int
    full_name: str
    unit_id: int
    unit_name: str
    cpf: str
    registration_number: str
    content: str


class QrPunchCreate(BaseModel):
    employee_id: int
    occurred_at: datetime
    content: str = Field(min_length=1, max_length=200)
    qr_image: str = Field(min_length=1)
    selfie_image: str = Field(min_length=1)
    note: str | None = Field(default=None, max_length=2000)


class FacePunchCreate(BaseModel):
    employee_id: int
    occurred_at: datetime
    image: str = Field(min_length=1)
    channel: Literal["online", "offline"]
    client_event_id: str | None = Field(default=None, min_length=1, max_length=64)
    note: str | None = Field(default=None, max_length=2000)


class FaceEmbeddingOut(BaseModel):
    employee_id: int
    person_id: int | None
    embedding: list[float]
    model_name: str
    model_version: str
    threshold: float
    updated_at: datetime | None = None


class PunchCorrectionCreate(BaseModel):
    employee_id: int
    punches: list[datetime] = Field(min_length=1, max_length=20)
    reason_id: int | None = None
    note: str | None = Field(default=None, max_length=2000)


class PunchRestorationCreate(BaseModel):
    employee_id: int
    day: date


class PunchCorrectionOut(BaseModel):
    employee_id: int
    day: date
    origin: Literal["manual", "original"]
    punches: list[PunchOut]


class OccurrenceCreate(BaseModel):
    employee_id: int
    kind: OccurrenceKind
    starts_on: date
    ends_on: date | None = None
    starts_at: datetime | None = None
    ends_at: datetime | None = None
    reason_id: int | None = None
    note: str | None = Field(default=None, max_length=2000)
    cid: str | None = Field(default=None, max_length=16)
    crm: str | None = Field(default=None, max_length=32)
    doctor_name: str | None = Field(default=None, max_length=255)
    photo_key: str | None = Field(default=None, max_length=512)


class OccurrenceUpdate(BaseModel):
    note: str | None = Field(default=None, max_length=2000)


class OccurrenceOut(BaseModel):
    id: int
    employee_id: int
    kind: str
    starts_on: date
    ends_on: date
    reason_id: int | None
    note: str | None
    source: str
    request_id: int | None
    starts_at: datetime | None
    ends_at: datetime | None
    cid: str | None
    crm: str | None
    doctor_name: str | None
    photo_key: str | None
    photo_url: str | None = None
    warning: str | None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class CertificatePhotoOut(BaseModel):
    key: str


class SelfiePhotoOut(BaseModel):
    key: str


class RequestCreate(BaseModel):
    kind: RequestKind
    reason_id: int | None = None
    note: str | None = Field(default=None, max_length=2000)
    starts_on: date | None = None
    ends_on: date | None = None
    occurred_at: datetime | None = None
    starts_at: datetime | None = None
    ends_at: datetime | None = None
    cid: str | None = Field(default=None, max_length=16)
    crm: str | None = Field(default=None, max_length=32)
    doctor_name: str | None = Field(default=None, max_length=255)
    photo_key: str | None = Field(default=None, max_length=512)
    punches: list[datetime] | None = Field(default=None, max_length=20)


class RequestUpdate(BaseModel):
    status: DecisionStatus
    decision_note: str | None = Field(default=None, max_length=2000)


class RequestEventOut(BaseModel):
    id: int
    status: str
    note: str | None
    person_id: int
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class RequestOut(BaseModel):
    id: int
    employee_id: int
    full_name: str
    kind: str
    status: str
    reason_id: int | None
    note: str | None
    starts_on: date | None
    ends_on: date | None
    occurred_at: datetime | None
    starts_at: datetime | None
    ends_at: datetime | None
    cid: str | None
    crm: str | None
    doctor_name: str | None
    photo_key: str | None
    photo_url: str | None = None
    punches: list[datetime]
    decision_note: str | None
    decided_at: datetime | None
    decided_by_person_id: int | None
    created_at: datetime
    events: list[RequestEventOut]

    model_config = ConfigDict(from_attributes=True)


class ClosingCreate(BaseModel):
    year: int | None = Field(default=None, ge=2000, le=2100)
    month: int | None = Field(default=None, ge=1, le=12)
    starts_on: date | None = None
    ends_on: date | None = None
    note: str | None = Field(default=None, max_length=2000)
    employee_ids: list[int] | None = None


class ClosingUpdate(BaseModel):
    status: Literal["open", "closed", "cancelled"]
    note: str | None = Field(default=None, max_length=2000)


class ClosingBankCreate(BaseModel):
    employee_id: int
    kind: Literal["credit", "debit", "settlement", "balance"]
    minutes: int | None = Field(default=None, ge=-100000, le=100000)
    note: str | None = Field(default=None, max_length=2000)


class ClosingBankSettlement(BaseModel):
    note: str | None = Field(default=None, max_length=2000)


class ClosingEventOut(BaseModel):
    id: int
    kind: str
    note: str | None
    person_id: int
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class ClosingBankEntryOut(BaseModel):
    id: int
    kind: str
    effect: str | None
    minutes: int
    note: str | None
    entry_on: date
    balance_before_minutes: int
    balance_after_minutes: int


class ClosingBankOut(BaseModel):
    employee_id: int
    full_name: str
    registration_number: str | None
    balance_minutes: int
    entries: list[ClosingBankEntryOut]


class ClosingDayOut(BaseModel):
    work_date: date
    punches: list[str]
    contracted_minutes: int
    worked_minutes: int
    overtime_minutes: int
    shortage_minutes: int
    delay_minutes: int
    night_additional_minutes: int
    night_minutes: int
    bank_minutes: int
    absence: bool


class ClosingPersonOut(BaseModel):
    employee_id: int
    full_name: str
    cpf: str
    registration_number: str | None
    unit_name: str | None
    hour_bank: bool
    contracted_minutes: int
    worked_minutes: int
    overtime_minutes: int
    night_minutes: int
    night_additional_minutes: int
    shortage_minutes: int
    delay_minutes: int
    absence_days: int
    bank_minutes: int
    balance_minutes: int | None
    days: list[ClosingDayOut]


class ClosingOut(BaseModel):
    id: int
    year: int
    month: int
    starts_on: date
    ends_on: date
    status: str
    note: str | None
    closed_at: datetime | None
    closed_by_person_id: int | None
    events: list[ClosingEventOut]
    people: list[ClosingPersonOut] = Field(default_factory=list)
    people_total: int = 0
    banks: list[ClosingBankOut] = Field(default_factory=list)

    model_config = ConfigDict(from_attributes=True)


class NoticeUpdate(BaseModel):
    read: bool | None = None


class NoticeOut(BaseModel):
    id: int
    person_id: int
    employee_id: int | None
    kind: str
    title: str
    body: str
    read_at: datetime | None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class NoticePreferenceCreate(BaseModel):
    kind: str = Field(min_length=1, max_length=64)
    enabled: bool
    channel: Literal["system", "email", "both"] = "both"


class NoticePreferenceUpdate(BaseModel):
    enabled: bool | None = None
    channel: Literal["system", "email", "both"] | None = None


class NoticePreferenceOut(BaseModel):
    id: int
    person_id: int
    kind: str
    enabled: bool
    channel: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class NoticeEmailUpdate(BaseModel):
    note: str | None = Field(default=None, max_length=2000)


class NoticeEmailOut(BaseModel):
    id: int
    person_id: int
    employee_id: int | None
    kind: str
    body: str
    address: str | None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class NoticeRunOut(BaseModel):
    created: int


PaymentMethod = Literal["pix", "boleto", "debit", "credit"]


class SubscriptionCreate(BaseModel):
    capacity: int
    payment_method: PaymentMethod


class SubscriptionUpdate(BaseModel):
    capacity: int | None = None
    payment_method: PaymentMethod | None = None


class SubscriptionOut(BaseModel):
    id: int
    status: str
    capacity: int
    payment_method: str
    price_cents: int
    monthly_amount_cents: int
    period_start: date
    period_end: date
    contracted_at: datetime


class ChargeUpdate(BaseModel):
    paid: bool | None = None


class ChargeOut(BaseModel):
    id: int
    subscription_id: int
    kind: str
    amount_cents: int
    capacity: int
    due_on: date
    status: str
    payment_method: str
    period_start: date
    period_end: date
    paid_at: datetime | None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class AuditUpdate(BaseModel):
    note: str | None = None


class AuditOut(BaseModel):
    id: int
    person_id: int
    action: str
    employee_id: int | None
    subject_kind: str
    subject_id: int
    previous_label: str | None
    new_label: str | None
    valid_from: date | None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class DashboardOut(BaseModel):
    active_employees: int
    punches_today: int
    pending_adjustments: int
    pending_allowances: int
    pending_certificates: int
    pending_leaves: int
    pending_vacations: int
    open_closings: int
    employee_capacity: int


class PayrollTotalOut(BaseModel):
    employee_id: int
    full_name: str
    cpf: str | None = None
    registration_number: str | None = None
    punch_count: int
    worked_minutes: int
    overtime_minutes: int
    night_additional_minutes: int
    shortage_minutes: int
    balance_minutes: int
    absence_days: int = 0
    allowance_days: int = 0
    vacation_days: int = 0
    leave_days: int = 0
    certificate_days: int = 0


class PayrollOut(BaseModel):
    year: int
    month: int
    items: list[PayrollTotalOut]


PayrollSystemEvent = Literal[
    "worked",
    "overtime",
    "night_additional",
    "shortage",
    "hour_bank_balance",
    "absence_days",
    "allowance_days",
    "vacation_days",
    "leave_days",
    "certificate_days",
]
PayrollTimeFormat = Literal["centesimal", "sexagesimal"]


class PayrollEventCreate(BaseModel):
    system_event: PayrollSystemEvent
    external_code: str = Field(min_length=1, max_length=32)
    time_format: PayrollTimeFormat = "centesimal"
    active: bool = True


class PayrollEventUpdate(BaseModel):
    system_event: PayrollSystemEvent | None = None
    external_code: str | None = Field(default=None, min_length=1, max_length=32)
    time_format: PayrollTimeFormat | None = None
    active: bool | None = None


class PayrollEventOut(BaseModel):
    id: int
    system_event: str
    external_code: str
    time_format: str
    active: bool

    model_config = ConfigDict(from_attributes=True)


class FiscalFileCreate(BaseModel):
    kind: Literal["afd", "aej", "payroll"]
    year: int | None = Field(default=None, ge=2000, le=2100)
    month: int | None = Field(default=None, ge=1, le=12)
    starts_on: date | None = None
    ends_on: date | None = None
    time_format: PayrollTimeFormat | None = None


class FiscalFileUpdate(BaseModel):
    note: str | None = Field(default=None, max_length=2000)


class FiscalFileListOut(BaseModel):
    id: int
    kind: str
    starts_on: date
    ends_on: date
    valid: bool
    invalidated_at: datetime | None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class FiscalFileOut(FiscalFileListOut):
    content: str


class FiscalJobOut(BaseModel):
    id: int
    kind: str
    starts_on: date
    ends_on: date
    status: str
    fiscal_file_id: int | None
    error: str | None
    created_at: datetime
    started_at: datetime | None
    finished_at: datetime | None

    model_config = ConfigDict(from_attributes=True)


class FiscalImportCreate(BaseModel):
    content: str = Field(min_length=1, max_length=500_000)


class FiscalImportOut(BaseModel):
    created: int
    ignored: int
    blocked: int


class TimeResultOut(BaseModel):
    work_date: date
    contracted_minutes: int
    worked_minutes: int
    delay_minutes: int
    overtime_minutes: int
    shortage_minutes: int
    bank_minutes: int
    night_minutes: int
    night_additional_minutes: int
    absence: bool
    incomplete: bool
    holiday: bool
    warnings: list[str]
    first_entry_at: datetime | None = None
    last_exit_at: datetime | None = None
    balance_minutes: int | None = None


class CalculationsOut(BaseModel):
    employee_id: int
    starts_on: date
    ends_on: date
    balance_minutes: int | None = None
    items: list[TimeResultOut]


class ReportCatalogOut(BaseModel):
    kind: str
    name: str


class ReportLineOut(BaseModel):
    employee_id: int | None
    full_name: str | None
    occurred_on: date
    title: str
    detail: str


class ReportOut(BaseModel):
    kind: str
    name: str
    starts_on: date
    ends_on: date
    items: list[ReportLineOut]
    total: int
    page: int
    limit: int


class HourBankEntryCreate(BaseModel):
    employee_id: int
    kind: Literal["credit", "debit", "settlement", "balance"]
    minutes: int | None = Field(default=None, ge=-100000, le=100000)
    entry_on: date | None = None
    note: str | None = Field(default=None, max_length=2000)


class HourBankEntryUpdate(BaseModel):
    kind: Literal["credit", "debit", "settlement", "balance"]
    minutes: int | None = Field(default=None, ge=-100000, le=100000)
    entry_on: date | None = None
    note: str | None = Field(default=None, max_length=2000)


class HourBankEntryOut(BaseModel):
    id: int
    employee_id: int
    kind: str
    minutes: int
    effect: str | None
    note: str | None
    entry_on: date
    closing_id: int | None
    created_by_person_id: int
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class HourBankOut(BaseModel):
    employee_id: int
    balance_minutes: int
    credit_minutes: int
    debit_minutes: int
    paid_overtime_minutes: int
    discounted_absence_minutes: int
    warning: str | None
