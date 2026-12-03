from sqlalchemy import (
    JSON,
    BigInteger,
    Boolean,
    Column,
    Date,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    LargeBinary,
    String,
    Text,
    UniqueConstraint,
    text,
)

from app.db.base import Base


def _tenant():
    return Column(BigInteger, ForeignKey("tenants.id", ondelete="CASCADE"), nullable=False, index=True)


class Job(Base):
    __tablename__ = "jobs"
    __table_args__ = (
        UniqueConstraint("tenant_id", "name", name="uq_job_tenant_name"),
        Index("ix_jobs_codigo_referencia", "tenant_id", "codigo_referencia", unique=True),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    name = Column(String(255), nullable=False)
    codigo_referencia = Column(String(64), nullable=True)


class Category(Base):
    __tablename__ = "categories"
    __table_args__ = (
        UniqueConstraint("tenant_id", "name", name="uq_category_tenant_name"),
        Index("ix_categories_codigo_referencia", "tenant_id", "codigo_referencia", unique=True),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    name = Column(String(255), nullable=False)
    codigo_referencia = Column(String(64), nullable=True)


class CategoryValue(Base):
    __tablename__ = "category_values"
    __table_args__ = (
        UniqueConstraint("category_id", "name", name="uq_category_value_name"),
        Index("ix_category_values_codigo_referencia", "category_id", "codigo_referencia", unique=True),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    category_id = Column(BigInteger, ForeignKey("categories.id"), nullable=False, index=True)
    name = Column(String(255), nullable=False)
    codigo_referencia = Column(String(64), nullable=True)


class Unit(Base):
    __tablename__ = "units"
    __table_args__ = (
        UniqueConstraint("tenant_id", "name", name="uq_unit_tenant_name"),
        Index("ix_units_codigo_referencia", "tenant_id", "codigo_referencia", unique=True),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    name = Column(String(255), nullable=False)
    codigo_referencia = Column(String(64), nullable=True)


class Team(Base):
    __tablename__ = "teams"
    __table_args__ = (
        UniqueConstraint("tenant_id", "unit_id", "name", name="uq_team_unit_name"),
        Index("ix_teams_codigo_referencia", "tenant_id", "codigo_referencia", unique=True),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    unit_id = Column(BigInteger, ForeignKey("units.id"), nullable=False, index=True)
    name = Column(String(255), nullable=False)
    codigo_referencia = Column(String(64), nullable=True)


class Journey(Base):
    __tablename__ = "journeys"
    __table_args__ = (
        UniqueConstraint("tenant_id", "name", name="uq_journey_tenant_name"),
        Index("ix_journeys_codigo_referencia", "tenant_id", "codigo_referencia", unique=True),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    name = Column(String(255), nullable=False)
    codigo_referencia = Column(String(64), nullable=True)
    morning_start = Column(String(5), nullable=True)
    morning_end = Column(String(5), nullable=True)
    afternoon_start = Column(String(5), nullable=True)
    afternoon_end = Column(String(5), nullable=True)
    note = Column(Text, nullable=True)
    kind = Column(String(16), nullable=False, default="programada")
    flexible = Column(Boolean, nullable=False, default=False)
    weekly_minutes = Column(Integer, nullable=True)


class JourneyVersion(Base):
    __tablename__ = "journey_versions"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    journey_id = Column(BigInteger, ForeignKey("journeys.id", ondelete="CASCADE"), nullable=False, index=True)
    valid_from = Column(Date, nullable=False)
    kind = Column(String(16), nullable=False)
    flexible = Column(Boolean, nullable=False, default=False)
    weekly_minutes = Column(Integer, nullable=True)


class JourneyDay(Base):
    __tablename__ = "journey_days"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    version_id = Column(BigInteger, ForeignKey("journey_versions.id", ondelete="CASCADE"), nullable=False, index=True)
    position = Column(Integer, nullable=False)
    off = Column(Boolean, nullable=False, default=False)


class JourneySpan(Base):
    __tablename__ = "journey_spans"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    day_id = Column(BigInteger, ForeignKey("journey_days.id", ondelete="CASCADE"), nullable=False, index=True)
    position = Column(Integer, nullable=False)
    starts_at = Column(String(5), nullable=False)
    ends_at = Column(String(5), nullable=False)


class Norm(Base):
    __tablename__ = "norms"
    __table_args__ = (
        UniqueConstraint("tenant_id", "name", name="uq_norm_tenant_name"),
        Index("ix_norms_codigo_referencia", "tenant_id", "codigo_referencia", unique=True),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    name = Column(String(255), nullable=False)
    codigo_referencia = Column(String(64), nullable=True)
    union_name = Column(String(255), nullable=False)
    kind = Column(String(16), nullable=False)
    valid_from = Column(Date, nullable=False)
    valid_to = Column(Date, nullable=True)
    tolerance_minutes = Column(Integer, nullable=False, default=10)
    minimum_interval = Column(String(5), nullable=False, default="01:00")
    night_start = Column(String(5), nullable=False, default="22:00")
    night_end = Column(String(5), nullable=False, default="05:00")
    night_additional_percent = Column(Integer, nullable=False, default=20)
    note = Column(Text, nullable=True)


class Holiday(Base):
    __tablename__ = "holidays"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    name = Column(String(255), nullable=False)
    holiday_date = Column(Date, nullable=False)
    note = Column(Text, nullable=True)


class Reason(Base):
    __tablename__ = "reasons"
    __table_args__ = (
        UniqueConstraint("tenant_id", "kind", "name", name="uq_reason_kind_name"),
        Index("ix_reasons_codigo_referencia", "tenant_id", "codigo_referencia", unique=True),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    kind = Column(String(32), nullable=False)
    name = Column(String(255), nullable=False)
    codigo_referencia = Column(String(64), nullable=True)
    active = Column(Boolean, nullable=False, default=True)


class Employee(Base):
    __tablename__ = "employees"
    __table_args__ = (
        UniqueConstraint("tenant_id", "cpf", name="uq_employee_tenant_cpf"),
        UniqueConstraint("tenant_id", "person_id", name="uq_employee_tenant_person"),
        UniqueConstraint("tenant_id", "registration_number", name="uq_employee_tenant_registration"),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    full_name = Column(String(255), nullable=False)
    cpf = Column(String(11), nullable=False)
    email = Column(String(255), nullable=True)
    person_id = Column(BigInteger, nullable=True, index=True)
    admission_date = Column(Date, nullable=False)
    note = Column(Text, nullable=True)
    hour_bank = Column(Boolean, nullable=False, default=False)
    registration_number = Column(String(32), nullable=True)
    clock_method = Column(String(16), nullable=False, default="simple")
    face_key = Column(String(255), nullable=True)


class EmployeeVigency(Base):
    __tablename__ = "employee_vigencies"
    __table_args__ = (
        Index("ix_employee_vigencies_employee_kind_dates", "employee_id", "kind", "valid_from", "valid_to"),
        Index("ix_employee_vigencies_tenant_kind_reference", "tenant_id", "kind", "reference_id"),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    employee_id = Column(BigInteger, ForeignKey("employees.id"), nullable=False, index=True)
    kind = Column(String(32), nullable=False)
    reference_id = Column(BigInteger, nullable=True)
    category_id = Column(BigInteger, ForeignKey("categories.id"), nullable=True, index=True)
    label = Column(String(255), nullable=False)
    valid_from = Column(Date, nullable=False)
    valid_to = Column(Date, nullable=True)
    note = Column(Text, nullable=True)
    cycle_day = Column(Integer, nullable=True)


class Punch(Base):
    __tablename__ = "punches"
    __table_args__ = (
        Index("ix_punches_tenant_employee_occurred", "tenant_id", "employee_id", "occurred_at"),
        Index(
            "ix_punches_tenant_occurred_valid",
            "tenant_id",
            "occurred_at",
            postgresql_where=text("valid IS TRUE"),
        ),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    employee_id = Column(BigInteger, ForeignKey("employees.id"), nullable=False, index=True)
    occurred_at = Column(DateTime(timezone=True), nullable=False)
    source = Column(String(32), nullable=False)
    request_id = Column(BigInteger, nullable=True)
    reason_id = Column(BigInteger, ForeignKey("reasons.id"), nullable=True)
    note = Column(Text, nullable=True)
    valid = Column(Boolean, nullable=False, default=True)
    voided_at = Column(DateTime(timezone=True), nullable=True)
    channel = Column(String(16), nullable=True)
    qr_image = Column(LargeBinary, nullable=True)
    selfie_image = Column(LargeBinary, nullable=True)
    face_image = Column(LargeBinary, nullable=True)
    qr_key = Column(String(255), nullable=True)
    selfie_key = Column(String(255), nullable=True)
    face_key = Column(String(255), nullable=True)
    client_event_id = Column(String(64), nullable=True)
    created_at = Column(DateTime(timezone=True), nullable=False)


class FaceEmbedding(Base):
    __tablename__ = "face_embeddings"
    __table_args__ = (
        UniqueConstraint("tenant_id", "employee_id", name="uq_face_embedding_employee"),
        Index("ix_face_embeddings_tenant_updated", "tenant_id", "updated_at"),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    employee_id = Column(BigInteger, ForeignKey("employees.id"), nullable=False, index=True)
    model_name = Column(String(64), nullable=False)
    model_version = Column(String(64), nullable=False)
    embedding = Column(JSON, nullable=False)
    updated_at = Column(DateTime(timezone=True), nullable=False)


class Occurrence(Base):
    __tablename__ = "occurrences"
    __table_args__ = (
        Index("ix_occurrences_tenant_employee_period", "tenant_id", "employee_id", "starts_on", "ends_on"),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    employee_id = Column(BigInteger, ForeignKey("employees.id"), nullable=False, index=True)
    kind = Column(String(32), nullable=False)
    starts_on = Column(Date, nullable=False)
    ends_on = Column(Date, nullable=False)
    reason_id = Column(BigInteger, ForeignKey("reasons.id"), nullable=True)
    note = Column(Text, nullable=True)
    source = Column(String(32), nullable=False)
    request_id = Column(BigInteger, nullable=True)
    starts_at = Column(DateTime(timezone=True), nullable=True)
    ends_at = Column(DateTime(timezone=True), nullable=True)
    cid = Column(String(16), nullable=True)
    crm = Column(String(32), nullable=True)
    doctor_name = Column(String(255), nullable=True)
    photo_key = Column(String(512), nullable=True)
    warning = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), nullable=False)


class TimeRequest(Base):
    __tablename__ = "requests"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    employee_id = Column(BigInteger, ForeignKey("employees.id"), nullable=False, index=True)
    kind = Column(String(32), nullable=False)
    status = Column(String(32), nullable=False)
    reason_id = Column(BigInteger, ForeignKey("reasons.id"), nullable=True)
    note = Column(Text, nullable=True)
    starts_on = Column(Date, nullable=True)
    ends_on = Column(Date, nullable=True)
    occurred_at = Column(DateTime(timezone=True), nullable=True)
    starts_at = Column(DateTime(timezone=True), nullable=True)
    ends_at = Column(DateTime(timezone=True), nullable=True)
    cid = Column(String(16), nullable=True)
    crm = Column(String(32), nullable=True)
    doctor_name = Column(String(255), nullable=True)
    photo_key = Column(String(512), nullable=True)
    decision_note = Column(Text, nullable=True)
    decided_at = Column(DateTime(timezone=True), nullable=True)
    decided_by_person_id = Column(BigInteger, nullable=True)
    created_at = Column(DateTime(timezone=True), nullable=False)


class RequestPunch(Base):
    __tablename__ = "request_punches"
    __table_args__ = (UniqueConstraint("request_id", "position", name="uq_request_punch_position"),)

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    request_id = Column(BigInteger, ForeignKey("requests.id"), nullable=False, index=True)
    occurred_at = Column(DateTime(timezone=True), nullable=False)
    position = Column(BigInteger, nullable=False)


class RequestEvent(Base):
    __tablename__ = "request_events"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    request_id = Column(BigInteger, ForeignKey("requests.id"), nullable=False, index=True)
    status = Column(String(32), nullable=False)
    note = Column(Text, nullable=True)
    person_id = Column(BigInteger, nullable=False)
    created_at = Column(DateTime(timezone=True), nullable=False)


class HourBankEntry(Base):
    __tablename__ = "hour_bank_entries"
    __table_args__ = (
        Index("ix_hour_bank_entries_tenant_employee_on", "tenant_id", "employee_id", "entry_on"),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    employee_id = Column(BigInteger, ForeignKey("employees.id"), nullable=False, index=True)
    kind = Column(String(32), nullable=False)
    minutes = Column(Integer, nullable=False)
    effect = Column(String(32), nullable=True)
    note = Column(Text, nullable=True)
    entry_on = Column(Date, nullable=False)
    closing_id = Column(BigInteger, ForeignKey("closings.id"), nullable=True, index=True)
    created_by_person_id = Column(BigInteger, nullable=False)
    created_at = Column(DateTime(timezone=True), nullable=False)


class Closing(Base):
    __tablename__ = "closings"
    __table_args__ = (
        Index("ix_closings_tenant_status_period", "tenant_id", "status", "starts_on", "ends_on"),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    year = Column(BigInteger, nullable=False)
    month = Column(BigInteger, nullable=False)
    starts_on = Column(Date, nullable=False)
    ends_on = Column(Date, nullable=False)
    status = Column(String(32), nullable=False)
    note = Column(Text, nullable=True)
    closed_at = Column(DateTime(timezone=True), nullable=True)
    closed_by_person_id = Column(BigInteger, nullable=True)


class ClosingMember(Base):
    __tablename__ = "closing_members"
    __table_args__ = (UniqueConstraint("closing_id", "employee_id", name="uq_closing_member"),)

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    closing_id = Column(BigInteger, ForeignKey("closings.id", ondelete="CASCADE"), nullable=False, index=True)
    employee_id = Column(BigInteger, ForeignKey("employees.id"), nullable=False, index=True)


class ClosingJourneyPin(Base):
    __tablename__ = "closing_journey_pins"
    __table_args__ = (
        UniqueConstraint("closing_id", "journey_id", "covers_from", name="uq_closing_journey_pin"),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    closing_id = Column(BigInteger, ForeignKey("closings.id", ondelete="CASCADE"), nullable=False, index=True)
    journey_id = Column(BigInteger, ForeignKey("journeys.id", ondelete="CASCADE"), nullable=False, index=True)
    version_id = Column(BigInteger, ForeignKey("journey_versions.id", ondelete="RESTRICT"), nullable=False, index=True)
    covers_from = Column(Date, nullable=False)


class ClosingEvent(Base):
    __tablename__ = "closing_events"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    closing_id = Column(BigInteger, ForeignKey("closings.id"), nullable=False, index=True)
    kind = Column(String(32), nullable=False)
    note = Column(Text, nullable=True)
    person_id = Column(BigInteger, nullable=False)
    created_at = Column(DateTime(timezone=True), nullable=False)


class NoticePreference(Base):
    __tablename__ = "notice_preferences"
    __table_args__ = (
        UniqueConstraint("tenant_id", "person_id", "kind", name="uq_notice_preference"),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    person_id = Column(BigInteger, nullable=False, index=True)
    kind = Column(String(64), nullable=False)
    enabled = Column(Boolean, nullable=False)
    channel = Column(String(16), nullable=False, default="both")
    created_at = Column(DateTime(timezone=True), nullable=False)


class NoticeEmail(Base):
    __tablename__ = "notice_emails"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    person_id = Column(BigInteger, nullable=False, index=True)
    employee_id = Column(BigInteger, nullable=True)
    kind = Column(String(64), nullable=False)
    body = Column(Text, nullable=False)
    address = Column(String(255), nullable=True)
    created_at = Column(DateTime(timezone=True), nullable=False)


class Notice(Base):
    __tablename__ = "notices"
    __table_args__ = (
        Index(
            "ix_notices_tenant_person_unread",
            "tenant_id",
            "person_id",
            postgresql_where=text("read_at IS NULL"),
        ),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    person_id = Column(BigInteger, nullable=False, index=True)
    employee_id = Column(BigInteger, nullable=True)
    kind = Column(String(64), nullable=False)
    title = Column(String(255), nullable=False)
    body = Column(Text, nullable=False)
    read_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), nullable=False)


class FiscalFile(Base):
    __tablename__ = "fiscal_files"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    kind = Column(String(32), nullable=False)
    starts_on = Column(Date, nullable=False)
    ends_on = Column(Date, nullable=False)
    content = Column(Text, nullable=False)
    valid = Column(Boolean, nullable=False, default=True)
    invalidated_at = Column(DateTime(timezone=True), nullable=True)
    created_by_person_id = Column(BigInteger, nullable=False)
    created_at = Column(DateTime(timezone=True), nullable=False)


class FiscalJob(Base):
    __tablename__ = "fiscal_jobs"
    __table_args__ = (Index("ix_fiscal_jobs_tenant_status", "tenant_id", "status"),)

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    kind = Column(String(32), nullable=False)
    starts_on = Column(Date, nullable=False)
    ends_on = Column(Date, nullable=False)
    time_format = Column(String(16), nullable=True)
    status = Column(String(16), nullable=False, default="pending")
    fiscal_file_id = Column(BigInteger, ForeignKey("fiscal_files.id", ondelete="SET NULL"), nullable=True)
    error = Column(Text, nullable=True)
    created_by_person_id = Column(BigInteger, nullable=False)
    created_at = Column(DateTime(timezone=True), nullable=False)
    started_at = Column(DateTime(timezone=True), nullable=True)
    finished_at = Column(DateTime(timezone=True), nullable=True)


class PayrollEvent(Base):
    __tablename__ = "payroll_events"
    __table_args__ = (
        UniqueConstraint("tenant_id", "system_event", name="uq_payroll_event_system"),
        UniqueConstraint("tenant_id", "external_code", name="uq_payroll_event_code"),
    )

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    system_event = Column(String(64), nullable=False)
    external_code = Column(String(32), nullable=False)
    time_format = Column(String(16), nullable=False, default="centesimal")
    active = Column(Boolean, nullable=False, default=True)


class Audit(Base):
    __tablename__ = "audits"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    person_id = Column(BigInteger, nullable=False)
    action = Column(String(255), nullable=False)
    employee_id = Column(BigInteger, nullable=True, index=True)
    subject_kind = Column(String(32), nullable=False)
    subject_id = Column(BigInteger, nullable=False)
    previous_label = Column(String(255), nullable=True)
    new_label = Column(String(255), nullable=True)
    valid_from = Column(Date, nullable=True)
    created_at = Column(DateTime(timezone=True), nullable=False)


class Subscription(Base):
    __tablename__ = "subscriptions"
    __table_args__ = (UniqueConstraint("tenant_id", name="uq_subscription_tenant"),)

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    status = Column(String(32), nullable=False)
    capacity = Column(Integer, nullable=False)
    payment_method = Column(String(16), nullable=False)
    period_start = Column(Date, nullable=False)
    period_end = Column(Date, nullable=False)
    contracted_at = Column(DateTime(timezone=True), nullable=False)


class Charge(Base):
    __tablename__ = "charges"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    subscription_id = Column(BigInteger, ForeignKey("subscriptions.id"), nullable=False, index=True)
    kind = Column(String(16), nullable=False)
    amount_cents = Column(Integer, nullable=False)
    capacity = Column(Integer, nullable=False)
    due_on = Column(Date, nullable=False)
    status = Column(String(16), nullable=False)
    payment_method = Column(String(16), nullable=False)
    period_start = Column(Date, nullable=False)
    period_end = Column(Date, nullable=False)
    paid_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), nullable=False)


class ClockDevice(Base):
    __tablename__ = "clock_devices"
    __table_args__ = (UniqueConstraint("public_id", name="uq_clock_device_public_id"),)

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    public_id = Column(String(80), nullable=False)
    created_at = Column(DateTime(timezone=True), nullable=False)


class ClockReleaseCode(Base):
    __tablename__ = "clock_release_codes"
    __table_args__ = (UniqueConstraint("code_hash", name="uq_clock_release_codes_code_hash"),)

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    tenant_id = _tenant()
    code_hash = Column(String(64), nullable=False, index=True)
    expires_at = Column(DateTime(timezone=True), nullable=False)
    used_at = Column(DateTime(timezone=True), nullable=True)
    created_by_person_id = Column(BigInteger, nullable=False)
    created_at = Column(DateTime(timezone=True), nullable=False)


class ClockDeviceGrant(Base):
    __tablename__ = "clock_device_grants"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    device_id = Column(BigInteger, ForeignKey("clock_devices.id"), nullable=False, index=True)
    tenant_id = _tenant()
    token_hash = Column(String(64), nullable=False)
    created_at = Column(DateTime(timezone=True), nullable=False)
    revoked_at = Column(DateTime(timezone=True), nullable=True)


class ClockEnrollAttempt(Base):
    __tablename__ = "clock_enroll_attempts"

    id = Column(BigInteger, primary_key=True, autoincrement=True)
    public_id = Column(String(80), nullable=False, index=True)
    failed_at = Column(DateTime(timezone=True), nullable=False)
