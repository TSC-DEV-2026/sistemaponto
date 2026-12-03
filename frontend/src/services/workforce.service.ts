import { api, ensureCsrf } from "@/services/api"
import type { ApiResponse, Page } from "@/types/api"
import { apiErrorMessage } from "@/utils/api-error"

export type NamedRecord = {
  id: number
  name: string
  codigo_referencia?: string | null
  unit_id?: number
  union_name?: string | null
  kind?: string
  active?: boolean
  morning_start?: string | null
  morning_end?: string | null
  afternoon_start?: string | null
  afternoon_end?: string | null
  days?: { position?: number; off: boolean; spans: { starts_at: string; ends_at: string }[] }[]
  weekly_minutes?: number | null
  flexible?: boolean
  tolerance_minutes?: number
  minimum_interval?: string
  night_start?: string | null
  night_end?: string | null
  night_additional_percent?: number
  note?: string | null
  valid_from?: string | null
  valid_to?: string | null
  holiday_date?: string | null
}

export type EmployeeCategory = {
  category_id: number
  name: string
  value_id: number
  value_name: string
}

export type Employee = {
  id: number
  full_name: string
  cpf: string
  email: string | null
  person_id: number | null
  admission_date: string
  note: string | null
  hour_bank: boolean
  registration_number: string | null
  clock_method: string
  face_key: string | null
  face_url: string | null
  situation: string | null
  job_label: string | null
  journey_label: string | null
  unit_label: string | null
  team_label: string | null
  norm_label: string | null
  manager_label: string | null
  managers?: EmployeeManager[]
  categories?: EmployeeCategory[]
}

export type EmployeeManager = {
  vigency_id: number
  reference_id: number | null
  name: string
}

export type Vigency = {
  id: number
  employee_id: number
  kind: string
  reference_id: number | null
  category_id?: number | null
  label: string
  valid_from: string
  valid_to: string | null
  note: string | null
  cycle_day?: number | null
}

export type Punch = {
  id: number
  employee_id: number
  occurred_at: string
  source: string
  request_id: number | null
  reason_id: number | null
  note: string | null
  valid: boolean
  voided_at: string | null
  channel: string | null
  created_at: string
  qr_key: string | null
  selfie_key: string | null
  face_key: string | null
  qr_url: string | null
  selfie_url: string | null
  face_url: string | null
}

export type PunchCode = {
  employee_id: number
  unit_id: number
  unit_name: string
  cpf: string
  registration_number: string
  content: string
}

export type Occurrence = {
  id: number
  employee_id: number
  kind: string
  starts_on: string
  ends_on: string
  starts_at: string | null
  ends_at: string | null
  reason_id: number | null
  note: string | null
  source: string
  request_id: number | null
  cid: string | null
  crm: string | null
  doctor_name: string | null
  photo_key: string | null
  photo_url: string | null
  warning: string | null
  created_at: string
}

export type RequestEvent = {
  id: number
  status: string
  note: string | null
  person_id: number
  created_at: string
}

export type TimeRequest = {
  id: number
  employee_id: number
  full_name: string
  kind: string
  status: string
  reason_id: number | null
  note: string | null
  starts_on: string | null
  ends_on: string | null
  occurred_at: string | null
  starts_at: string | null
  ends_at: string | null
  cid: string | null
  crm: string | null
  doctor_name: string | null
  photo_key: string | null
  photo_url: string | null
  punches: string[]
  decision_note: string | null
  decided_at: string | null
  decided_by_person_id: number | null
  created_at: string
  events: RequestEvent[]
}

export type ClosingEvent = {
  id: number
  kind: string
  note: string | null
  person_id: number
  created_at: string
}

export type ClosingBankEntry = {
  id: number
  kind: string
  effect: string | null
  minutes: number
  note: string | null
  entry_on: string
  balance_before_minutes?: number | null
  balance_after_minutes?: number | null
}

export type ClosingBank = {
  employee_id: number
  full_name: string
  registration_number: string | null
  balance_minutes: number
  entries: ClosingBankEntry[]
}

export type ClosingDay = {
  work_date: string
  punches: string[]
  contracted_minutes: number
  worked_minutes: number
  overtime_minutes: number
  shortage_minutes: number
  delay_minutes: number
  night_minutes: number
  night_additional_minutes: number
  bank_minutes: number
  absence: boolean
}

export type ClosingPerson = {
  employee_id: number
  full_name: string
  cpf: string
  registration_number: string | null
  unit_name: string | null
  hour_bank: boolean
  contracted_minutes: number
  worked_minutes: number
  overtime_minutes: number
  night_minutes: number
  night_additional_minutes: number
  shortage_minutes: number
  delay_minutes: number
  absence_days: number
  bank_minutes: number
  balance_minutes: number | null
  days?: ClosingDay[]
}

export type Closing = {
  id: number
  year: number
  month: number
  starts_on: string
  ends_on: string
  status: string
  note: string | null
  closed_at: string | null
  closed_by_person_id: number | null
  events: ClosingEvent[]
  people?: ClosingPerson[]
  people_total?: number
  banks?: ClosingBank[]
}

export type Notice = {
  id: number
  person_id: number
  employee_id: number | null
  kind: string
  title: string
  body: string
  read_at: string | null
  created_at: string
}

export type NoticePreference = {
  id: number
  person_id: number
  kind: string
  enabled: boolean
  channel: string
  created_at: string
}

export type NoticeEmail = {
  id: number
  person_id: number
  employee_id: number | null
  kind: string
  body: string
  address: string | null
  created_at: string
}

export type Subscription = {
  id: number
  status: string
  capacity: number
  payment_method: string
  price_cents: number
  monthly_amount_cents: number
  period_start: string
  period_end: string
  contracted_at: string
}

export type Charge = {
  id: number
  subscription_id: number
  kind: string
  amount_cents: number
  capacity: number
  due_on: string
  status: string
  payment_method: string
  period_start: string
  period_end: string
  paid_at: string | null
  created_at: string
}

export type Audit = {
  id: number
  person_id: number
  action: string
  employee_id: number | null
  subject_kind: string
  subject_id: number
  previous_label: string | null
  new_label: string | null
  valid_from: string | null
  created_at: string
}

export type Dashboard = {
  active_employees: number
  punches_today: number
  pending_adjustments: number
  pending_allowances: number
  pending_certificates: number
  pending_leaves: number
  pending_vacations: number
  open_closings: number
  employee_capacity: number
}

export type Payroll = {
  year: number
  month: number
  items: {
    employee_id: number
    full_name: string
    cpf?: string | null
    registration_number?: string | null
    punch_count: number
    worked_minutes: number
    overtime_minutes: number
    night_additional_minutes: number
    shortage_minutes: number
    balance_minutes: number
    absence_days?: number
    allowance_days?: number
    vacation_days?: number
    leave_days?: number
    certificate_days?: number
  }[]
}

export type PayrollEvent = {
  id: number
  system_event: string
  external_code: string
  time_format: "centesimal" | "sexagesimal"
  active: boolean
}

export type FiscalFile = {
  id: number
  kind: string
  starts_on: string
  ends_on: string
  content?: string
  valid: boolean
  invalidated_at: string | null
  created_at: string
}

export type FiscalJob = {
  id: number
  kind: string
  starts_on: string
  ends_on: string
  status: string
  fiscal_file_id: number | null
  error: string | null
  created_at: string
  started_at: string | null
  finished_at: string | null
}

export type FiscalImport = {
  created: number
  ignored: number
  blocked: number
}

export type TimeResult = {
  work_date: string
  contracted_minutes: number
  worked_minutes: number
  delay_minutes: number
  overtime_minutes: number
  shortage_minutes: number
  bank_minutes: number
  night_minutes: number
  night_additional_minutes: number
  absence: boolean
  incomplete: boolean
  holiday: boolean
  warnings: string[]
  first_entry_at?: string | null
  last_exit_at?: string | null
  balance_minutes?: number | null
}

export type Calculations = {
  employee_id: number
  starts_on: string
  ends_on: string
  balance_minutes?: number | null
  items: TimeResult[]
}

export type ReportCatalogItem = {
  kind: string
  name: string
}

export type ReportLine = {
  employee_id: number | null
  full_name: string | null
  occurred_on: string
  title: string
  detail: string
}

export type Report = {
  kind: string
  name: string
  starts_on: string
  ends_on: string
  items: ReportLine[]
  total: number
  page: number
  limit: number
}

export type HourBank = {
  employee_id: number
  balance_minutes: number
  credit_minutes: number
  debit_minutes: number
  paid_overtime_minutes: number
  discounted_absence_minutes: number
  warning: string | null
}

export type HourBankEntry = {
  id: number
  employee_id: number
  kind: string
  minutes: number
  effect: string | null
  note: string | null
  entry_on: string
  closing_id?: number | null
  created_by_person_id: number
  created_at: string
}

async function read<T>(work: () => Promise<{ data: ApiResponse<T> }>): Promise<T> {
  try {
    const response = await work()
    return response.data.data as T
  } catch (error) {
    throw new Error(apiErrorMessage(error))
  }
}

function write<T>(work: () => Promise<{ data: ApiResponse<T> }>): Promise<T> {
  return ensureCsrf().then(() => read(work))
}

export function notifyNoticesChanged() {
  window.dispatchEvent(new Event("notices-changed"))
}

export function unreadNoticeCount() {
  return read<{ total: number }>(() => api.get<ApiResponse<{ total: number }>>("/notices/unread-count"))
}

export const employeePickFields = "id,full_name,cpf,registration_number,person_id,clock_method"

export function listRecords<T>(path: string, params?: Record<string, string | number | boolean | undefined>) {
  return read<Page<T>>(() => api.get<ApiResponse<Page<T>>>(path, { params }))
}

export function getRecord<T>(path: string, id: number, params?: Record<string, string | number | undefined>) {
  return read<T>(() => api.get<ApiResponse<T>>(`${path}/${id}`, params ? { params } : undefined))
}

export type ClosingCandidate = {
  id: number
  full_name: string
  registration_number: string | null
  hour_bank: boolean
}

export function closingCandidates(params: Record<string, string | number | undefined>) {
  const query: Record<string, string | number> = {}
  for (const [key, value] of Object.entries(params)) {
    if (value !== undefined && value !== "") query[key] = value
  }
  return read<ClosingCandidate[]>(() => api.get<ApiResponse<ClosingCandidate[]>>("/closings/candidates", { params: query }))
}

export function launchClosingBank(id: number, body: { employee_id: number; kind: "credit" | "debit" | "settlement" | "balance"; minutes?: number; note: string }) {
  return write<Closing>(() => api.post<ApiResponse<Closing>>(`/closings/${id}/bank`, body))
}

export function clearClosingBank(id: number, employeeId: number) {
  return write<Closing>(() => api.delete<ApiResponse<Closing>>(`/closings/${id}/bank/${employeeId}`))
}

export function settleClosingBanks(id: number, note: string) {
  return write<Closing>(() => api.post<ApiResponse<Closing>>(`/closings/${id}/bank-settlement`, { note }))
}

export function uploadCertificatePhoto(file: File) {
  const body = new FormData()
  body.append("file", file)
  return write<{ key: string }>(() => api.post<ApiResponse<{ key: string }>>("/certificate-photos", body))
}

export function uploadSelfie(file: File) {
  const body = new FormData()
  body.append("file", file)
  return write<{ key: string }>(() => api.post<ApiResponse<{ key: string }>>("/selfie-photos", body))
}

export type QrCard = {
  employee_id: number
  full_name: string
  unit_id: number
  unit_name: string
  cpf: string
  registration_number: string
  content: string
}

export async function listQrCards() {
  const first = await listRecords<QrCard>("/qr-cards", { page: 1, limit: 100 })
  const items = [...first.items]
  const pages = Math.max(1, Math.ceil(first.total / first.limit))
  for (let page = 2; page <= pages; page += 1) {
    const next = await listRecords<QrCard>("/qr-cards", { page, limit: 100 })
    items.push(...next.items)
  }
  return items
}

export function getPunchCode(employeeId: number) {
  return read<PunchCode>(() => api.get<ApiResponse<PunchCode>>("/punch-codes", { params: { employee_id: employeeId } }))
}

export function createRecord<T>(path: string, body: Record<string, unknown>) {
  return write<T>(() => api.post<ApiResponse<T>>(path, body))
}

async function wait(ms: number) {
  await new Promise((resolve) => setTimeout(resolve, ms))
}

export async function generateFiscalFile(body: Record<string, unknown>) {
  const job = await createRecord<FiscalJob>("/fiscal-files", body)
  let current = job
  for (let attempt = 0; attempt < 180; attempt += 1) {
    if (current.status === "done" && current.fiscal_file_id) {
      return getRecord<FiscalFile>("/fiscal-files", current.fiscal_file_id)
    }
    if (current.status === "failed") {
      throw new Error(current.error || "Não foi possível gerar o arquivo.")
    }
    await wait(1000)
    current = await getRecord<FiscalJob>("/fiscal-files/jobs", current.id)
  }
  throw new Error("A geração do arquivo demorou demais.")
}

export function updateRecord<T>(path: string, id: number, body: Record<string, unknown>) {
  return write<T>(() => api.put<ApiResponse<T>>(`${path}/${id}`, body))
}

export function removeRecord(path: string, id: number) {
  return write<null>(() => api.delete<ApiResponse<null>>(`${path}/${id}`))
}

export function getDashboard() {
  return read<Dashboard>(() => api.get<ApiResponse<Dashboard>>("/dashboard"))
}

export function getPayroll(year: number, month: number) {
  return read<Payroll>(() => api.get<ApiResponse<Payroll>>("/payroll-totals", { params: { year, month } }))
}

export function getHourBank(employeeId: number) {
  return read<HourBank>(() => api.get<ApiResponse<HourBank>>("/hour-bank", { params: { employee_id: employeeId } }))
}

export function getReport(
  kind: string,
  startsOn: string,
  endsOn: string,
  page: number,
  employeeId?: number,
  limit = 20,
  extra?: Record<string, string>,
  exportAll = false,
) {
  return read<Report>(() =>
    api.get<ApiResponse<Report>>("/reports", {
      params: {
        kind,
        starts_on: startsOn,
        ends_on: endsOn,
        page,
        limit,
        employee_id: employeeId,
        ...(exportAll ? { export: true } : {}),
        ...extra,
      },
    }),
  )
}

export function getCalculations(employeeId: number, startsOn: string, endsOn: string) {
  return read<Calculations>(() =>
    api.get<ApiResponse<Calculations>>("/calculations", {
      params: { employee_id: employeeId, starts_on: startsOn, ends_on: endsOn },
    }),
  )
}
