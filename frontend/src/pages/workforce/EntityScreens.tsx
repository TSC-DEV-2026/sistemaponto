import { createContext, FormEvent, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from "react"
import { Calendar, ChevronDown, ChevronUp, CircleCheck, Clock, Eye, FileText, Pencil, Plus, QrCode, Save, Search, Trash2, type LucideIcon } from "lucide-react"
import { Link, useNavigate, useParams, useSearchParams } from "react-router-dom"

import { canOperate } from "@/navigation"
import { canonicalTab } from "@/route-slugs"
import { conceptIcon } from "@/utils/concept-icons"

import { authInputClass } from "@/components/auth-screen"
import { ActionForm } from "@/components/ui/action-form"
import { ActionTip } from "@/components/ui/action-tip"
import { BackLink } from "@/components/ui/back-link"
import { Button } from "@/components/ui/button"
import { ConfirmDeleteDialog } from "@/components/ui/confirm-delete-dialog"
import { DatePickerField } from "@/components/ui/date-picker-field"
import { DurationField } from "@/components/ui/duration-field"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { ListPlaceholder } from "@/components/ui/list-placeholder"
import { SlidingHighlight } from "@/components/ui/sliding-highlight"
import { Spinner } from "@/components/ui/spinner"
import { SiteSelect } from "@/components/ui/site-select"
import { optionsOf, type CatalogField } from "@/components/workforce/CatalogPanel"
import { moduleCardClass, moduleDangerIconClass, moduleFieldClass, moduleIconClass, moduleLabelClass, modulePrimaryClass, moduleQuietClass, moduleTextClass } from "@/components/workforce/module-visual"
import { FilterSelect, ListPager, ListSearch, usePagedList, type ListParams } from "@/components/workforce/list-controls"
import { createRecord, getRecord, listQrCards, removeRecord, updateRecord, type Employee, type NamedRecord } from "@/services/workforce.service"
import { useAuthStore } from "@/store/auth.store"
import { toastError, toastWarning } from "@/store/toast.store"
import { cn } from "@/utils/cn"
import { formatCpf } from "@/utils/digits"
import { clockMethodLabel, normKindLabel, reasonUseLabel, showDate, situationLabel } from "@/utils/labels"
import { catalogs } from "@/pages/workforce/catalogs"
import { journeyDetail } from "@/pages/workforce/journey"
import { JourneyRecordPage } from "@/pages/workforce/JourneyRecordPage"
import { qrCardsPdf } from "@/utils/qr-cards-pdf"

function EmptyMark() {
  return <span className="font-medium text-ui-slate-soft">Não informado</span>
}

function FieldMark({ icon: Icon }: { icon: LucideIcon }) {
  return (
    <span className="flex h-[38px] w-[38px] shrink-0 items-center justify-center rounded-[10px] bg-brand-wash text-brand-cta" aria-hidden>
      <Icon className="h-[18px] w-[18px]" strokeWidth={1.75} />
    </span>
  )
}

function catalogFieldIcon(field: CatalogField, fallback: LucideIcon) {
  if (field.type === "date") return Calendar
  if (field.type === "time" || field.type === "number" || field.type === "duration") return Clock
  if (field.type === "textarea") return FileText
  if (field.name === "kind") return conceptIcon.reason
  if (field.name === "union_name") return conceptIcon.norm
  if (field.name === "unit_id") return conceptIcon.unit
  if (field.name === "active" || field.type === "checkbox") return CircleCheck
  return fallback
}

function RecordFacts({ fields, fallback, shown }: { fields: CatalogField[]; fallback: LucideIcon; shown: (field: CatalogField) => ReactNode }) {
  return (
    <dl className="grid w-full grid-cols-1 gap-3 sm:grid-cols-2">
      {fields.map((field) => (
        <RecordField key={field.name} icon={catalogFieldIcon(field, fallback)} label={field.label} wide={field.type === "textarea" || fields.length === 1}>
          {shown(field)}
        </RecordField>
      ))}
    </dl>
  )
}

function RecordField({ icon, label, wide = false, children }: { icon: LucideIcon; label: string; wide?: boolean; children: ReactNode }) {
  return (
    <div className={cn("flex h-full min-h-[66px] w-full min-w-0 items-center gap-3 rounded-xl border border-brand-field bg-white px-3.5 py-3 shadow-[0_1px_2px_rgb(var(--ui-shadow-alt)/0.04)] transition-[border-color,box-shadow] duration-200 hover:border-brand-mist hover:shadow-[0_4px_12px_rgb(var(--ui-shadow-alt)/0.05)] motion-reduce:transition-none", wide && "sm:col-span-2")}>
      <FieldMark icon={icon} />
      <div className="min-w-0">
        <dt className="text-xs leading-4 text-ui-slate">{label}</dt>
        <dd className="mt-0.5 min-w-0 text-[15px] font-semibold leading-5 text-ui-ink-strong [overflow-wrap:anywhere]">{children}</dd>
      </div>
    </div>
  )
}

export const TabAction = createContext<(node: ReactNode) => void>(() => {})

type ListSelect = {
  key: string
  label: string
  options: { value: string; label: string }[]
  valueType?: "string" | "number" | "boolean"
  source?: string
}

function selectedFilters(selects: ListSelect[], chosen: Record<string, string>): ListParams {
  const params: ListParams = {}
  for (const select of selects) {
    const raw = chosen[select.key]
    if (!raw) continue
    if (select.valueType === "number") params[select.key] = Number(raw)
    else if (select.valueType === "boolean") params[select.key] = raw === "true"
    else params[select.key] = raw
  }
  return params
}

type Row = { id: number }

function JourneySearch({ id, value, onChange, onSearch }: { id: string; value: string; onChange: (value: string) => void; onSearch: () => void }) {
  return (
    <div className="flex flex-col gap-2 sm:flex-row sm:items-end">
      <div className="min-w-0 flex-1 space-y-1.5">
        <Label className="text-sm font-semibold text-ui-heading" htmlFor={id}>
          Pesquisar
        </Label>
        <div className="relative">
          <Input
            id={id}
            value={value}
            placeholder="Pesquisar"
            className={cn(authInputClass(), "!h-11")}
            onChange={(event) => onChange(event.target.value)}
            onKeyDown={(event) => {
              if (event.key !== "Enter") return
              event.preventDefault()
              onSearch()
            }}
          />
          <Search className="pointer-events-none absolute left-[14px] top-1/2 z-10 h-[18px] w-[18px] -translate-y-1/2 text-ui-slate-soft" strokeWidth={1.75} aria-hidden />
        </div>
      </div>
      <Button type="button" className={modulePrimaryClass} onClick={onSearch}>
        <Search className="h-4 w-4" />
        Pesquisar
      </Button>
    </div>
  )
}

function PeopleSearch({
  id,
  value,
  placeholder,
  onChange,
  onSearch,
  title,
  lead,
  fieldLabel = "Pesquisar",
}: {
  id: string
  value: string
  placeholder: string
  onChange: (value: string) => void
  onSearch: () => void
  title?: string
  lead?: string
  fieldLabel?: string
}) {
  return (
    <div className="space-y-4">
      {title ? (
        <div className="flex items-center gap-3">
          <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-brand-cta/10 text-brand-cta" aria-hidden>
            <Search className="h-5 w-5" strokeWidth={1.75} />
          </span>
          <div className="min-w-0">
            <h2 className="text-lg font-semibold text-ui-ink">{title}</h2>
            {lead ? <p className="text-sm text-ui-slate">{lead}</p> : null}
          </div>
        </div>
      ) : null}
      <div className="flex flex-col gap-3 sm:flex-row sm:items-end">
        <div className="min-w-0 flex-1 space-y-2">
          <Label className={moduleLabelClass} htmlFor={id}>
            {fieldLabel}
          </Label>
          <div className="relative">
            <Search className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-ui-slate-soft" strokeWidth={1.75} aria-hidden />
            <Input
              id={id}
              value={value}
              placeholder={placeholder}
              className={cn(moduleFieldClass, "pl-10")}
              onChange={(event) => onChange(event.target.value)}
              onKeyDown={(event) => {
                if (event.key !== "Enter") return
                event.preventDefault()
                onSearch()
              }}
            />
          </div>
        </div>
        <Button type="button" className={cn(modulePrimaryClass, "h-12 shrink-0")} onClick={onSearch}>
          <Search className="h-4 w-4" />
          Pesquisar
        </Button>
      </div>
    </div>
  )
}

function initialsOf(name: string) {
  const parts = name.trim().split(/\s+/).filter(Boolean)
  if (parts.length === 0) return "?"
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase()
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase()
}

function asEmployee(item: object): Employee | null {
  if ("full_name" in item && "cpf" in item && "admission_date" in item) return item as Employee
  return null
}

export function SortArrows({ active, dir }: { active: boolean; dir: "asc" | "desc" }) {
  return (
    <span className="inline-flex flex-col" aria-hidden>
      <ChevronUp className={cn("h-3.5 w-3.5", active && dir === "asc" ? "text-brand-cta" : "text-ui-line")} strokeWidth={2.5} />
      <ChevronDown className={cn("-mt-1.5 h-3.5 w-3.5", active && dir === "desc" ? "text-brand-cta" : "text-ui-line")} strokeWidth={2.5} />
    </span>
  )
}

function blankForm(fields: CatalogField[]) {
  const next: Record<string, string> = {}
  for (const field of fields) {
    next[field.name] = field.defaultValue ?? (field.type === "checkbox" ? "true" : "")
  }
  return next
}

function bodyFrom(fields: CatalogField[], form: Record<string, string>, kind?: string) {
  const body: Record<string, unknown> = {}
  if (kind) {
    body.kind = kind
  }
  for (const field of fields) {
    const raw = form[field.name] ?? ""
    if (field.type === "checkbox") {
      body[field.name] = raw === "true"
    } else if (field.type === "number") {
      body[field.name] = raw.trim() ? Number(raw) : null
    } else if (field.name.endsWith("_id")) {
      body[field.name] = raw ? Number(raw) : null
    } else {
      body[field.name] = raw.trim() ? raw.trim() : null
    }
  }
  return body
}

export function DomainTabs({
  lead,
  tabs,
  module = false,
  people = false,
  organization = false,
  action: actionSlot = null,
}: {
  title: string
  lead?: string
  tabs: { id: string; label: string; panel: ReactNode; icon?: LucideIcon }[]
  module?: boolean
  people?: boolean
  organization?: boolean
  action?: ReactNode
}) {
  const [params, setParams] = useSearchParams()
  const navigate = useNavigate()
  const [action, setAction] = useState<ReactNode>(null)
  const requested = canonicalTab(params.get("tab") || params.get("aba"))
  const current = tabs.some((tab) => tab.id === requested) ? requested : tabs[0].id
  const selected = tabs.find((tab) => tab.id === current) ?? tabs[0]

  useEffect(() => {
    if (people && requested === "categories") {
      navigate("/structure?tab=categories", { replace: true })
      return
    }
    const aligned = !params.has("aba") && params.get("tab") === current
    if (aligned) return
    const next = new URLSearchParams(params)
    next.delete("aba")
    next.set("tab", current)
    setParams(next, { replace: true })
  }, [current, params, setParams, people, requested, navigate])

  return (
    <TabAction.Provider value={setAction}>
      <div className="w-full min-w-0 space-y-5">
        {module || people || organization || !lead ? null : <p className="text-sm text-muted-foreground">{lead}</p>}
        <div className="flex flex-col gap-3 sm:flex-row sm:flex-wrap sm:items-center sm:justify-between">
          <SlidingHighlight className={module || people || organization ? "inline-flex max-w-full flex-wrap rounded-xl bg-ui-line-muted p-1" : "flex flex-wrap gap-2"} role="tablist">
            {tabs.map((tab) =>
              module || people || organization ? (
                <button
                  key={tab.id}
                  type="button"
                  role="tab"
                  aria-selected={tab.id === current}
                  data-slide-active={tab.id === current ? "true" : undefined}
                  className={cn(
                    "relative z-10 inline-flex items-center justify-center gap-2 rounded-lg px-4 py-2 text-sm font-medium transition-colors duration-200 motion-reduce:transition-none",
                    tab.id === current ? "text-brand-cta" : "text-zinc-600 hover:text-zinc-900",
                  )}
                  onClick={() => setParams({ tab: tab.id })}
                >
                  {tab.icon ? <tab.icon className="h-4 w-4" strokeWidth={1.75} aria-hidden /> : null}
                  {tab.label}
                </button>
              ) : (
                <Button key={tab.id} type="button" size="sm" variant={tab.id === current ? "default" : "outline"} onClick={() => setParams({ tab: tab.id })}>
                  {tab.icon ? <tab.icon className="h-4 w-4" strokeWidth={1.75} aria-hidden /> : null}
                  {tab.label}
                </Button>
              ),
            )}
          </SlidingHighlight>
          {actionSlot ?? action}
        </div>
        {selected.panel}
      </div>
    </TabAction.Provider>
  )
}

export function RecordList<T extends Row>({
  path,
  filters,
  selects = [],
  newTo,
  newLabel,
  viewTo,
  editTo,
  nameOf,
  codeOf,
  detailOf,
  empty,
  extra = null,
  presentation,
  mark: Mark,
  searchPlaceholder = "Pesquisar",
  searchTitle,
  searchLead,
  searchFieldLabel,
  extraParams = {},
}: {
  path: string
  filters?: (query: string) => ListParams
  selects?: ListSelect[]
  newTo: string
  newLabel: string
  viewTo: (id: number) => string
  editTo: (id: number) => string
  nameOf: (item: T) => string
  codeOf?: (item: T) => string | null | undefined
  detailOf?: (item: T) => string
  empty: string
  extra?: ReactNode
  presentation?: "journey" | "people" | "organization"
  mark?: LucideIcon
  searchPlaceholder?: string
  searchTitle?: string
  searchLead?: string
  searchFieldLabel?: string
  extraParams?: ListParams
}) {
  const canEdit = canOperate(useAuthStore((state) => state.user?.role))
  const setTabAction = useContext(TabAction)
  const journey = presentation === "journey"
  const people = presentation === "people"
  const organization = presentation === "organization"
  const [query, setQuery] = useState("")
  const [chosen, setChosen] = useState<Record<string, string>>({})
  const [pending, setPending] = useState<{ id: number; name: string } | null>(null)
  const [sort, setSort] = useState<{ key: string; dir: "asc" | "desc" } | null>(null)
  const list = usePagedList<T>(path, {
    ...(filters ? filters(query) : query.trim() ? { name: query.trim() } : {}),
    ...selectedFilters(selects, chosen),
    ...extraParams,
  })

  useEffect(() => {
    const create = canEdit ? (
      <Button asChild className={journey || people || organization ? cn(modulePrimaryClass, "shrink-0", organization && "w-full sm:w-auto") : undefined}>
        <Link to={newTo}>
          <Plus className="h-4 w-4" />
          {newLabel}
        </Link>
      </Button>
    ) : null
    if (!create && !extra) {
      setTabAction(null)
      return () => setTabAction(null)
    }
    setTabAction(
      <div className={cn("flex flex-wrap justify-end gap-2", organization && "w-full sm:w-auto")}>
        {extra}
        {create}
      </div>,
    )
    return () => setTabAction(null)
  }, [extra, canEdit, journey, newLabel, newTo, organization, people, setTabAction])

  async function onDelete() {
    if (!pending) return
    try {
      await removeRecord(path, pending.id)
      setPending(null)
      list.reload()
    } catch {
      // O interceptor já avisou o erro.
    }
  }

  const deleteDialog = (
    <ConfirmDeleteDialog
      open={pending !== null}
      title={pending ? `Excluir ${pending.name}?` : "Excluir?"}
      description="Este registro sai da lista."
      detail={pending?.name}
      onClose={() => setPending(null)}
      onConfirm={onDelete}
    />
  )

  function toggleSort(key: string) {
    setSort((current) => {
      if (current?.key !== key) return { key, dir: "asc" }
      if (current.dir === "asc") return { key, dir: "desc" }
      return null
    })
  }

  function sortText(item: T, key: string) {
    const person = asEmployee(item)
    if (person) {
      if (key === "situation") return situationLabel[person.situation || ""] || ""
      if (key === "clock") return clockMethodLabel[person.clock_method] || person.clock_method
      if (key === "admission") return person.admission_date || ""
      return person.full_name
    }
    if (key === "codigo") return (codeOf?.(item) || "").trim()
    return nameOf(item)
  }

  const catalogWithCode = Boolean(codeOf)
  const rows =
    (!people && !organization) || !sort
      ? list.items
      : [...list.items].sort((left, right) => sortText(left, sort.key).localeCompare(sortText(right, sort.key), "pt-BR") * (sort.dir === "asc" ? 1 : -1))

  function sortButton(key: string, label: string) {
    const active = sort?.key === key
    return (
      <button type="button" className="inline-flex items-center gap-1.5 text-sm font-semibold text-ui-slate transition-colors duration-200 hover:text-ui-slate-deep" onClick={() => toggleSort(key)}>
        {label}
        <SortArrows active={active} dir={sort?.dir ?? "asc"} />
      </button>
    )
  }

  if (organization) {
    const MarkIcon = Mark ?? conceptIcon.unit
    return (
      <div className="w-full min-w-0 space-y-4">
        <section className={moduleCardClass}>
          <div className="flex items-center gap-3">
            <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-brand-cta/10 text-brand-cta" aria-hidden>
              <Search className="h-5 w-5" strokeWidth={1.75} />
            </span>
            <div className="min-w-0">
              <h2 className="text-lg font-semibold text-ui-ink">{searchTitle}</h2>
              {searchLead ? <p className="text-sm text-ui-slate">{searchLead}</p> : null}
            </div>
          </div>
          <div className={cn("mt-4 grid w-full grid-cols-1 items-end gap-3", selects.length > 0 ? "lg:grid-cols-[minmax(0,1fr)_auto_auto]" : "lg:grid-cols-[minmax(0,1fr)_auto]")}>
            <div className="min-w-0 space-y-2">
              <Label className={moduleLabelClass} htmlFor={`search-${path}`}>
                {searchFieldLabel || (catalogWithCode ? "Nome ou código de referência" : "Nome")}
              </Label>
              <div className="relative min-w-0 w-full">
                <Search className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-ui-slate-soft" strokeWidth={1.75} aria-hidden />
                <Input
                  id={`search-${path}`}
                  value={query}
                  placeholder={searchPlaceholder}
                  className={cn(moduleFieldClass, "pl-10")}
                  onChange={(event) => setQuery(event.target.value)}
                  onKeyDown={(event) => {
                    if (event.key !== "Enter") return
                    event.preventDefault()
                    list.reload()
                  }}
                />
              </div>
            </div>
            {selects.map((select) => (
              <div key={select.key} className="min-w-0 space-y-2 lg:w-56">
                <Label className={moduleLabelClass} htmlFor={`filter-${path}-${select.key}`}>
                  {select.label}
                </Label>
                <SiteSelect
                  id={`filter-${path}-${select.key}`}
                  value={chosen[select.key] ?? ""}
                  placeholder="Todos"
                  icon={select.key === "unit_id" ? conceptIcon.unit : select.key === "kind" ? conceptIcon.reason : select.key === "active" ? CircleCheck : undefined}
                  searchable={Boolean(select.source)}
                  searchPath={select.source}
                  searchPlaceholder={`Pesquisar ${select.label.toLocaleLowerCase("pt-BR")}`}
                  className="h-12 shadow-[0_4px_10px_rgb(var(--ui-shadow)/0.035)]"
                  options={[{ value: "", label: "Todos" }, ...select.options]}
                  onChange={(value) => setChosen((current) => ({ ...current, [select.key]: value }))}
                />
              </div>
            ))}
            <Button type="button" className={cn(modulePrimaryClass, "h-12 shrink-0")} onClick={list.reload}>
              <Search className="h-4 w-4" />
              Pesquisar
            </Button>
          </div>
        </section>
        <section className="overflow-hidden rounded-[14px] border border-ui-line bg-white shadow-[0_8px_24px_rgb(var(--ui-shadow)/0.04)]">
          {list.loading && rows.length === 0 && !list.error ? (
            <div className="flex justify-center px-5 py-10 sm:px-6" role="status" aria-live="polite">
              <Spinner label="Carregando os registros" className="h-8 w-8 text-brand-cta" />
            </div>
          ) : rows.length === 0 && !list.error ? (
            <div className="px-5 py-10 text-center sm:px-6">
              <span className="mx-auto flex h-16 w-16 items-center justify-center rounded-full bg-brand-cta/8 text-brand-cta">
                <MarkIcon className="h-6 w-6" strokeWidth={1.75} aria-hidden />
              </span>
              <p className="mt-4 text-[15px] font-semibold text-ui-ink">{empty}</p>
              <p className="mt-1 text-sm text-brand-quiet">A consulta não encontrou registros.</p>
            </div>
          ) : (
            <div>
              <table className="w-full border-collapse">
                <colgroup>
                  {catalogWithCode ? <col className="w-[38%]" /> : null}
                  <col />
                  <col className="w-[1%]" />
                </colgroup>
                <thead>
                  <tr className="border-b border-ui-wash">
                    {catalogWithCode ? (
                      <th className="px-4 py-3 text-left align-middle font-semibold">
                        <div className="flex min-w-0 items-center gap-3">
                          <span className="w-10 shrink-0" aria-hidden />
                          {sortButton("codigo", "Código de Referência")}
                        </div>
                      </th>
                    ) : null}
                    <th className="px-4 py-3 text-left align-middle font-semibold">
                      {catalogWithCode ? (
                        sortButton("name", "Nome")
                      ) : (
                        <div className="flex min-w-0 items-center gap-3">
                          <span className="w-10 shrink-0" aria-hidden />
                          {sortButton("name", "Nome")}
                        </div>
                      )}
                    </th>
                    <th className="whitespace-nowrap px-4 py-3 text-center align-middle text-sm font-semibold text-ui-slate">Ações</th>
                  </tr>
                </thead>
                <tbody>
                  {rows.map((item) => {
                    const code = (codeOf?.(item) || "").trim()
                    const detail = detailOf?.(item)
                    return (
                      <tr key={item.id} className="border-b border-ui-wash transition-colors duration-200 last:border-b-0 hover:bg-brand-soft-alt motion-reduce:transition-none">
                        {catalogWithCode ? (
                          <td className="px-4 py-3.5 align-middle">
                            <div className="flex min-h-10 min-w-0 items-center gap-3">
                              <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-[10px] bg-brand-tint text-brand-cta" aria-hidden>
                                <MarkIcon className="h-[18px] w-[18px]" strokeWidth={1.75} />
                              </span>
                              <div className="flex min-h-10 min-w-0 items-center text-sm font-medium text-ui-slate-deep">
                                <span className="truncate">{code || <EmptyMark />}</span>
                              </div>
                            </div>
                          </td>
                        ) : null}
                        <td className="px-4 py-3.5 align-middle">
                          {catalogWithCode ? (
                            <div className="min-w-0">
                              <span className="block truncate font-semibold leading-5 text-ui-ink">{nameOf(item)}</span>
                              {detail ? <span className="mt-0.5 block truncate text-sm leading-5 text-ui-slate">{detail}</span> : null}
                            </div>
                          ) : (
                            <div className="flex min-h-10 min-w-0 items-center gap-3">
                              <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-[10px] bg-brand-tint text-brand-cta" aria-hidden>
                                <MarkIcon className="h-[18px] w-[18px]" strokeWidth={1.75} />
                              </span>
                              <span className="min-w-0">
                                <span className="block truncate font-semibold leading-5 text-ui-ink">{nameOf(item)}</span>
                                {detail ? <span className="mt-0.5 block truncate text-sm leading-5 text-ui-slate">{detail}</span> : null}
                              </span>
                            </div>
                          )}
                        </td>
                        <td className="whitespace-nowrap px-4 py-3.5 text-center align-middle">
                          <div className="inline-flex min-h-10 items-center justify-center gap-1.5">
                            <ActionTip label="Visualizar">
                              <Button asChild variant="outline" className={moduleIconClass}>
                                <Link to={viewTo(item.id)} aria-label={`Visualizar ${nameOf(item)}`}>
                                  <Eye className="h-4 w-4" strokeWidth={1.75} />
                                </Link>
                              </Button>
                            </ActionTip>
                            {canEdit ? (
                              <ActionTip label="Editar">
                                <Button asChild variant="outline" className={moduleIconClass}>
                                  <Link to={editTo(item.id)} aria-label={`Editar ${nameOf(item)}`}>
                                    <Pencil className="h-4 w-4" strokeWidth={1.75} />
                                  </Link>
                                </Button>
                              </ActionTip>
                            ) : null}
                            {canEdit ? (
                              <ActionTip label="Excluir">
                                <Button type="button" variant="outline" className={moduleDangerIconClass} aria-label={`Excluir ${nameOf(item)}`} onClick={() => setPending({ id: item.id, name: nameOf(item) })}>
                                  <Trash2 className="h-4 w-4" strokeWidth={1.75} />
                                </Button>
                              </ActionTip>
                            ) : null}
                          </div>
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>
          )}
          {rows.length > 0 || list.total > 0 ? (
            <div className="border-t border-ui-wash px-4 py-3">
              <ListPager page={list.page} pageSize={list.pageSize} total={list.total} onPage={list.setPage} onPageSize={list.setPageSize} tone="module" />
            </div>
          ) : null}
        </section>
        {deleteDialog}
      </div>
    )
  }

  return (
    <div className={journey ? "w-full rounded-[14px] border border-ui-line-soft bg-white p-5 shadow-[0_8px_24px_rgb(var(--ui-shadow)/0.04)]" : "space-y-4"}>
      {journey ? (
        <div>
          <h2 className="text-lg font-semibold text-brand-ink">Jornadas</h2>
          <p className="mt-1 text-sm text-brand-quiet">Consulte as jornadas cadastradas.</p>
        </div>
      ) : null}
      {people ? (
        <section className={moduleCardClass}>
          <PeopleSearch
            id={`search-${path}`}
            value={query}
            placeholder={searchPlaceholder}
            title={searchTitle}
            lead={searchLead}
            fieldLabel={searchFieldLabel}
            onChange={setQuery}
            onSearch={list.reload}
          />
        </section>
      ) : journey ? (
        <div className="mt-[18px]">
          <JourneySearch id={`search-${path}`} value={query} onChange={setQuery} onSearch={list.reload} />
        </div>
      ) : (
        <ListSearch id={`search-${path}`} value={query} onChange={setQuery} onSearch={list.reload} />
      )}
      {selects.length > 0 ? (
        <div className="flex flex-wrap gap-3">
          {selects.map((select) => select.source ? (
            <div key={select.key} className="min-w-40 flex-1 space-y-2">
              <Label htmlFor={`filter-${path}-${select.key}`}>{select.label}</Label>
              <SiteSelect
                id={`filter-${path}-${select.key}`}
                value={chosen[select.key] ?? ""}
                placeholder="Todos"
                searchable
                searchPath={select.source}
                searchPlaceholder={`Pesquisar ${select.label.toLocaleLowerCase("pt-BR")}`}
                options={[{ value: "", label: "Todos" }, ...select.options]}
                onChange={(value) => setChosen((current) => ({ ...current, [select.key]: value }))}
              />
            </div>
          ) : (
            <FilterSelect
              key={select.key}
              id={`filter-${path}-${select.key}`}
              label={select.label}
              value={chosen[select.key] ?? ""}
              options={select.options}
              onChange={(value) => setChosen((current) => ({ ...current, [select.key]: value }))}
            />
          ))}
        </div>
      ) : null}
      <div className={people ? "overflow-hidden rounded-[14px] border border-ui-line bg-white shadow-[0_8px_24px_rgb(var(--ui-shadow)/0.04)]" : "contents"}>
      {people ? (
        <div className="overflow-x-auto">
          <table className="w-full min-w-[760px] border-collapse">
            <colgroup>
              {catalogWithCode && path !== "/employees" ? <col className="w-[38%]" /> : null}
              <col />
              {path === "/employees" ? (
                <>
                  <col className="w-[8.5rem]" />
                  <col className="w-[13rem]" />
                  <col className="w-[8rem]" />
                </>
              ) : null}
              <col className="w-[1%]" />
            </colgroup>
            <thead>
              <tr className="border-b border-ui-wash">
                {catalogWithCode && path !== "/employees" ? (
                  <th className="px-4 py-3 text-left align-middle font-semibold">
                    <div className="flex min-w-0 items-center gap-3">
                      <span className="w-10 shrink-0" aria-hidden />
                      {sortButton("codigo", "Código de Referência")}
                    </div>
                  </th>
                ) : null}
                <th className="px-4 py-3 text-left align-middle font-semibold">
                  {catalogWithCode && path !== "/employees" ? (
                    sortButton("name", "Nome")
                  ) : (
                    <div className="flex min-w-0 items-center gap-3">
                      <span className="w-10 shrink-0" aria-hidden />
                      {sortButton("name", "Nome")}
                    </div>
                  )}
                </th>
                {path === "/employees" ? (
                  <>
                    <th className="px-4 py-3 text-left font-semibold">{sortButton("situation", "Situação")}</th>
                    <th className="px-4 py-3 text-left font-semibold">{sortButton("clock", "Tipo de registro")}</th>
                    <th className="px-4 py-3 text-left font-semibold">{sortButton("admission", "Admissão")}</th>
                  </>
                ) : null}
                <th className="whitespace-nowrap px-4 py-3 text-center align-middle text-sm font-semibold text-ui-slate">Ações</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((item) => {
                const person = asEmployee(item)
                const code = (codeOf?.(item) || "").trim()
                const showCodeFirst = catalogWithCode && !person
                const actions = (
                    <div className="inline-flex justify-center gap-1.5">
                      <ActionTip label="Visualizar">
                        <Button asChild variant="outline" className={moduleIconClass}>
                          <Link to={viewTo(item.id)} aria-label={`Visualizar ${nameOf(item)}`}>
                            <Eye className="h-4 w-4" strokeWidth={1.75} />
                          </Link>
                        </Button>
                      </ActionTip>
                      {canEdit ? (
                        <ActionTip label="Editar">
                          <Button asChild variant="outline" className={moduleIconClass}>
                            <Link to={editTo(item.id)} aria-label={`Editar ${nameOf(item)}`}>
                              <Pencil className="h-4 w-4" strokeWidth={1.75} />
                            </Link>
                          </Button>
                        </ActionTip>
                      ) : null}
                      {canEdit ? (
                        <ActionTip label="Excluir">
                          <Button type="button" variant="outline" className={moduleDangerIconClass} aria-label={`Excluir ${nameOf(item)}`} onClick={() => setPending({ id: item.id, name: nameOf(item) })}>
                            <Trash2 className="h-4 w-4" strokeWidth={1.75} />
                          </Button>
                        </ActionTip>
                      ) : null}
                    </div>
                  )
                return (
                  <tr key={item.id} className="border-b border-ui-wash transition-colors duration-200 last:border-b-0 hover:bg-brand-soft-alt motion-reduce:transition-none">
                    {showCodeFirst ? (
                      <td className="px-4 py-3 align-middle">
                        <div className="flex min-w-0 items-center gap-3">
                          <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-[10px] bg-brand-tint text-brand-cta" aria-hidden>
                            {Mark ? <Mark className="h-[18px] w-[18px]" strokeWidth={1.75} /> : <conceptIcon.job className="h-[18px] w-[18px]" strokeWidth={1.75} />}
                          </span>
                          <span className="min-w-0 truncate text-sm font-medium text-ui-slate-deep">{code || <EmptyMark />}</span>
                        </div>
                      </td>
                    ) : null}
                    <td className="px-4 py-3 align-middle">
                      {showCodeFirst ? (
                        <div className="min-w-0">
                          <span className="block truncate font-semibold leading-5 text-ui-ink">{nameOf(item)}</span>
                          {detailOf?.(item) ? <span className="mt-0.5 block truncate text-sm leading-5 text-ui-slate">{detailOf(item)}</span> : null}
                        </div>
                      ) : (
                        <div className="flex min-w-0 items-center gap-3">
                          {person ? (
                            <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-brand-tint text-sm font-semibold text-brand-ink-deep" aria-hidden>
                              {initialsOf(person.full_name)}
                            </span>
                          ) : (
                            <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-[10px] bg-brand-tint text-brand-cta" aria-hidden>
                              {Mark ? <Mark className="h-[18px] w-[18px]" strokeWidth={1.75} /> : <conceptIcon.job className="h-[18px] w-[18px]" strokeWidth={1.75} />}
                            </span>
                          )}
                          <span className="min-w-0">
                            <span className="block truncate font-semibold leading-5 text-ui-ink">{nameOf(item)}</span>
                            {person || detailOf?.(item) ? <span className="mt-0.5 block truncate text-sm leading-5 text-ui-slate">{person ? formatCpf(person.cpf) : detailOf?.(item)}</span> : null}
                          </span>
                        </div>
                      )}
                    </td>
                    {person ? (
                      <>
                        <td className="px-4 py-3 align-middle">
                          <span className={cn("inline-flex h-7 items-center rounded-full px-3 text-[13px] font-semibold leading-none", person.situation === "active" ? "bg-brand-cta/14 text-brand-ink-strong" : "bg-ui-wash text-ui-slate-mid")}>
                            {situationLabel[person.situation || ""] || "Sem situação"}
                          </span>
                        </td>
                        <td className="px-4 py-3 align-middle text-sm leading-5 text-ui-slate-deep">{clockMethodLabel[person.clock_method] || person.clock_method}</td>
                        <td className="px-4 py-3 align-middle text-sm leading-5 text-ui-slate">{showDate(person.admission_date)}</td>
                      </>
                    ) : null}
                    <td className="whitespace-nowrap px-4 py-3 text-center align-middle">{actions}</td>
                  </tr>
                )
              })}
              {rows.length === 0 ? (
                <tr>
                  <td className="px-4 py-10 text-center text-sm text-ui-slate" colSpan={path === "/employees" ? 5 : catalogWithCode ? 3 : 2}>
                    {list.loading ? <span className="inline-flex w-full justify-center"><Spinner /></span> : empty}
                  </td>
                </tr>
              ) : null}
            </tbody>
          </table>
        </div>
      ) : null}
      {people ? null : (
      <ul className={journey ? "mt-4 space-y-2" : "divide-y divide-border rounded-lg border border-border bg-card"}>
        {rows.map((item) => {
          const detail = detailOf?.(item)
          if (journey) {
            return (
              <li key={item.id} className="group/card flex min-h-16 min-w-0 flex-col gap-1.5 rounded-xl border border-ui-line bg-white px-4 py-3 shadow-[0_4px_12px_rgb(var(--ui-shadow)/0.035),0_8px_20px_rgb(var(--ui-shadow)/0.035)] [transition:transform_220ms_cubic-bezier(0.22,1,0.36,1),border-color_220ms_ease,box-shadow_220ms_ease] hover:border-ui-slate-faint hover:shadow-[0_8px_20px_rgb(var(--ui-shadow)/0.075),0_16px_32px_rgb(var(--ui-shadow)/0.055)] motion-safe:hover:-translate-y-0.5 sm:flex-row sm:items-center motion-reduce:transition-none motion-reduce:hover:translate-y-0">
                <Link
                  to={viewTo(item.id)}
                  aria-label={`Visualizar ${nameOf(item)}`}
                  className="flex min-w-0 flex-1 items-center gap-3 rounded-lg focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-cta/40"
                >
                  <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-[10px] bg-emerald-50 text-brand-cta" aria-hidden>
                    <Clock className="h-[18px] w-[18px]" strokeWidth={1.75} />
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="block truncate font-semibold text-brand-ink">{nameOf(item)}</span>
                    {detail ? <span className="mt-[3px] block truncate text-sm text-brand-quiet">{detail}</span> : null}
                  </span>
                  <ActionTip label="Visualizar">
                    <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-[10px] border border-ui-line bg-white text-ui-slate [transition:background-color_180ms_ease,color_180ms_ease,border-color_180ms_ease,box-shadow_180ms_ease,transform_180ms_ease] group-hover/card:border-ui-line-chip hover:!border-brand-cta/25 hover:!bg-brand-cta/8 hover:!text-brand-cta hover:!shadow-[0_4px_12px_rgb(var(--brand-cta)/0.10)] motion-safe:hover:!-translate-y-px motion-reduce:transition-none motion-reduce:hover:!translate-y-0">
                      <Eye className="h-4 w-4" strokeWidth={1.75} />
                    </span>
                  </ActionTip>
                </Link>
                {canEdit ? (
                  <div className="flex shrink-0 gap-1.5">
                    <ActionTip label="Editar">
                      <Button asChild variant="outline" className={moduleIconClass}>
                        <Link to={editTo(item.id)} aria-label="Editar jornada">
                          <Pencil className="h-4 w-4" strokeWidth={1.75} />
                        </Link>
                      </Button>
                    </ActionTip>
                    <ActionTip label="Excluir">
                      <Button type="button" variant="outline" className={moduleDangerIconClass} aria-label="Excluir jornada" onClick={() => setPending({ id: item.id, name: nameOf(item) })}>
                        <Trash2 className="h-4 w-4" strokeWidth={1.75} />
                      </Button>
                    </ActionTip>
                  </div>
                ) : null}
              </li>
            )
          }
          return (
            <li key={item.id} className="flex items-center justify-between gap-3 px-4 py-3 text-sm">
              <div>
                <p>{nameOf(item)}</p>
                {detail ? <p className="text-muted-foreground">{detail}</p> : null}
              </div>
              <div className="flex gap-1">
                <ActionTip label="Visualizar">
                  <Button asChild size="sm" variant="outline">
                    <Link to={viewTo(item.id)} aria-label="Visualizar">
                      <Eye className="h-4 w-4" />
                    </Link>
                  </Button>
                </ActionTip>
                {canEdit ? (
                  <ActionTip label="Editar">
                    <Button asChild size="sm" variant="outline">
                      <Link to={editTo(item.id)} aria-label="Editar">
                        <Pencil className="h-4 w-4" />
                      </Link>
                    </Button>
                  </ActionTip>
                ) : null}
                {canEdit ? (
                  <ActionTip label="Excluir">
                    <Button type="button" size="sm" variant="outline" aria-label="Excluir" onClick={() => setPending({ id: item.id, name: nameOf(item) })}>
                      <Trash2 className="h-4 w-4" />
                    </Button>
                  </ActionTip>
                ) : null}
              </div>
            </li>
          )
        })}
        {list.items.length === 0 ? <ListPlaceholder loading={list.loading} empty={empty} className={journey ? "rounded-xl border border-dashed border-ui-line-soft px-4 py-6 text-center" : undefined} /> : null}
      </ul>
      )}
      <div className={people ? "border-t border-ui-wash px-4 py-3" : journey ? "mt-4 border-t border-ui-panel pt-3" : undefined}>
        <ListPager page={list.page} pageSize={list.pageSize} total={list.total} onPage={list.setPage} onPageSize={list.setPageSize} tone="module" density={journey ? "compact" : "default"} />
      </div>
      </div>
      {deleteDialog}
    </div>
  )
}

function downloadPdf(bytes: Uint8Array<ArrayBuffer>, filename: string) {
  const blob = new Blob([bytes], { type: "application/pdf" })
  const url = URL.createObjectURL(blob)
  const link = document.createElement("a")
  link.href = url
  link.download = filename
  link.click()
  URL.revokeObjectURL(url)
}

export function EmployeeList() {
  const [busy, setBusy] = useState(false)
  const printCards = useCallback(async () => {
    setBusy(true)
    try {
      const cards = await listQrCards()
      if (cards.length === 0) {
        toastWarning("Nenhum QR Code para imprimir. O funcionário precisa usar essa modalidade, ter matrícula e empresa vigente.")
        return
      }
      downloadPdf(qrCardsPdf(cards), "qr-codes.pdf")
    } catch (caught) {
      toastError(caught instanceof Error ? caught.message : "Não foi possível gerar o PDF.")
    } finally {
      setBusy(false)
    }
  }, [])
  const extra = useMemo(
    () => (
      <Button type="button" variant="outline" className={cn(moduleQuietClass, "h-11 shrink-0 hover:border-brand-cta/25 hover:bg-brand-tint hover:text-brand-cta")} disabled={busy} onClick={() => printCards()}>
        <QrCode className="h-4 w-4" />
        Gerar QR Code
      </Button>
    ),
    [busy, printCards],
  )
  return (
    <div className="space-y-3">
      <RecordList<Employee>
        path="/employees"
        filters={(query) => {
          const text = query.trim()
          return text ? { q: text } : {}
        }}
        newTo="/employees/new"
        newLabel="Novo funcionário"
        viewTo={(id) => `/employees/${id}`}
        editTo={(id) => `/employees/${id}/edit`}
        nameOf={(item) => item.full_name}
        detailOf={(item) =>
          [formatCpf(item.cpf), item.registration_number, situationLabel[item.situation || ""] || "Sem situação", clockMethodLabel[item.clock_method] || item.clock_method, showDate(item.admission_date)]
            .filter((part) => part)
            .join(" · ")
        }
        empty="Nenhum funcionário."
        extra={extra}
        presentation="people"
        searchTitle="Pesquisar funcionários"
        searchLead="Consulte os funcionários cadastrados."
        searchFieldLabel="Nome, CPF ou matrícula"
        searchPlaceholder="Pesquisar por nome, CPF ou matrícula"
      />
    </div>
  )
}

const linkedSelects: Record<string, { key: string; label: string; source: string }> = {
  teams: { key: "unit_id", label: "Empresa", source: "/units" },
}

const reasonUseOptions = [
  { value: "allowance", label: "Abono" },
  { value: "certificate", label: "Atestado" },
  { value: "absence", label: "Falta" },
  { value: "adjustment", label: "Correção" },
]

const organizationCopy: Record<string, { title: string; lead: string; mark: LucideIcon; fieldLabel?: string }> = {
  units: { title: "Pesquisar empresas", lead: "Consulte as empresas cadastradas.", mark: conceptIcon.unit, fieldLabel: "Nome ou código de referência" },
  teams: { title: "Pesquisar equipes", lead: "Consulte as equipes cadastradas.", mark: conceptIcon.team, fieldLabel: "Nome ou código de referência" },
  categories: { title: "Pesquisar categorias", lead: "Consulte as categorias cadastradas.", mark: conceptIcon.category, fieldLabel: "Nome ou código de referência" },
  norms: { title: "Pesquisar normas", lead: "Consulte as normas cadastradas.", mark: conceptIcon.norm, fieldLabel: "Nome ou código de referência" },
  holidays: { title: "Pesquisar feriados", lead: "Consulte os feriados cadastrados.", mark: conceptIcon.holiday },
  reasons: { title: "Pesquisar motivos", lead: "Consulte os motivos cadastrados.", mark: conceptIcon.reason },
}

const peopleCopy: Record<string, { title: string; lead: string; fieldLabel: string; placeholder: string }> = {
  jobs: { title: "Pesquisar funções", lead: "Consulte as funções cadastradas.", fieldLabel: "Nome ou código de referência", placeholder: "Buscar por nome ou código de referência..." },
  journeys: { title: "Pesquisar jornadas", lead: "Consulte as jornadas cadastradas.", fieldLabel: "Nome ou código de referência", placeholder: "Buscar por nome ou código de referência..." },
  categories: { title: "Pesquisar categorias", lead: "Consulte as categorias cadastradas.", fieldLabel: "Nome ou código de referência", placeholder: "Buscar por nome ou código de referência..." },
}

export function CatalogList({ catalog, presentation }: { catalog: string; presentation?: "journey" | "people" | "organization" }) {
  const entry = catalogs[catalog]
  const linked = linkedSelects[catalog]
  const [linkedOptions, setLinkedOptions] = useState<{ value: string; label: string }[]>([])
  useEffect(() => {
    if (!linked) return
    let active = true
    optionsOf(linked.source)
      .then((options) => {
        if (active) setLinkedOptions(options)
      })
      .catch(() => {
        if (active) setLinkedOptions([])
      })
    return () => {
      active = false
    }
  }, [linked])
  const selects: ListSelect[] = [
    ...(linked ? [{ key: linked.key, label: linked.label, options: linkedOptions, valueType: "number" as const, source: linked.source }] : []),
    ...(catalog === "reasons"
      ? [{ key: "kind", label: "Tipo", options: reasonUseOptions, valueType: "string" as const }]
      : []),
    ...(entry.kind ? [{ key: "active", label: "Situação", options: [{ value: "true", label: "Ativo" }, { value: "false", label: "Inativo" }], valueType: "boolean" as const }] : []),
  ]
  const hasCodigo = entry.fields.some((field) => field.name === "codigo_referencia")
  return (
    <RecordList<NamedRecord>
      path={entry.path}
      filters={(query) => ({
        ...(entry.kind ? { kind: entry.kind } : {}),
        ...(query.trim() ? { q: query.trim() } : {}),
      })}
      selects={selects}
      newTo={entry.kind ? `${entry.path}/new?kind=${entry.kind}` : `${entry.path}/new`}
      newLabel={entry.newLabel}
      viewTo={(id) => `${entry.path}/${id}`}
      editTo={(id) => `${entry.path}/${id}/edit`}
      nameOf={(item) => item.name}
      codeOf={hasCodigo ? (item) => item.codigo_referencia : undefined}
      detailOf={(item) => {
        const journey = journeyDetail(item)
        if (journey) return journey
        const parts = [
          item.union_name ? [normKindLabel[item.kind || ""] || "", item.union_name].filter((part) => part).join(" · ") : "",
          catalog === "reasons" && item.kind ? reasonUseLabel[item.kind] || item.kind : "",
          typeof item.active === "boolean" ? (item.active ? "Ativo" : "Inativo") : "",
          item.holiday_date ? showDate(item.holiday_date) : "",
        ].filter((part) => part)
        return parts.join(" · ")
      }}
      empty={entry.empty}
      presentation={presentation}
      searchTitle={organizationCopy[catalog]?.title || peopleCopy[catalog]?.title}
      searchLead={organizationCopy[catalog]?.lead || peopleCopy[catalog]?.lead}
      searchFieldLabel={organizationCopy[catalog]?.fieldLabel || peopleCopy[catalog]?.fieldLabel || (hasCodigo ? "Nome ou código de referência" : "Pesquisar")}
      searchPlaceholder={peopleCopy[catalog]?.placeholder || (hasCodigo ? "Buscar por nome ou código de referência..." : "Pesquisar")}
      mark={organizationCopy[catalog]?.mark ?? (catalog === "categories" ? conceptIcon.category : catalog === "jobs" ? conceptIcon.job : catalog === "journeys" ? conceptIcon.journey : undefined)}
    />
  )
}

function CategoryValues({ classificationId, canEdit }: { classificationId: number; canEdit: boolean }) {
  const [query, setQuery] = useState("")
  const [sort, setSortState] = useState<{ key: "codigo" | "name"; dir: "asc" | "desc" } | null>(null)
  const [pending, setPending] = useState<NamedRecord | null>(null)
  const list = usePagedList<NamedRecord>("/category-values", {
    category_id: classificationId,
    ...(query.trim() ? { q: query.trim() } : {}),
  })

  const rows = !sort
    ? list.items
    : [...list.items].sort((left, right) => {
        const leftText = sort.key === "codigo" ? left.codigo_referencia || "" : left.name
        const rightText = sort.key === "codigo" ? right.codigo_referencia || "" : right.name
        return leftText.localeCompare(rightText, "pt-BR") * (sort.dir === "asc" ? 1 : -1)
      })

  function toggleValueSort(key: "codigo" | "name") {
    setSortState((current) => {
      if (current?.key !== key) return { key, dir: "asc" }
      if (current.dir === "asc") return { key, dir: "desc" }
      return null
    })
  }

  async function remove() {
    if (!pending) return
    try {
      await removeRecord("/category-values", pending.id)
      setPending(null)
      list.reload()
    } catch {
      // O interceptor já avisou o erro.
    }
  }

  return (
    <div className="space-y-4">
      <section className={moduleCardClass}>
        <PeopleSearch
          id="classification-values-search"
          value={query}
          title="Pesquisar valores"
          lead="Consulte os valores cadastrados."
          fieldLabel="Nome ou código de referência"
          placeholder="Buscar por nome ou código de referência..."
          onChange={setQuery}
          onSearch={list.reload}
        />
      </section>
      <div className="overflow-hidden rounded-[14px] border border-ui-line bg-white shadow-[0_8px_24px_rgb(var(--ui-shadow)/0.04)]">
        <div>
          <table className="w-full border-collapse">
            <colgroup>
              <col className="w-[38%]" />
              <col />
              <col className="w-[1%]" />
            </colgroup>
            <thead>
              <tr className="border-b border-ui-wash">
                <th className="px-4 py-3 text-left align-middle font-semibold">
                  <div className="flex min-w-0 items-center gap-3">
                    <span className="w-10 shrink-0" aria-hidden />
                    <button type="button" className="inline-flex items-center gap-1.5 text-sm font-semibold text-ui-slate transition-colors duration-200 hover:text-ui-slate-deep" onClick={() => toggleValueSort("codigo")}>
                      Código de Referência
                      <SortArrows active={sort?.key === "codigo"} dir={sort?.dir ?? "asc"} />
                    </button>
                  </div>
                </th>
                <th className="px-4 py-3 text-left align-middle font-semibold">
                  <button type="button" className="inline-flex items-center gap-1.5 text-sm font-semibold text-ui-slate transition-colors duration-200 hover:text-ui-slate-deep" onClick={() => toggleValueSort("name")}>
                    Nome
                    <SortArrows active={sort?.key === "name"} dir={sort?.dir ?? "asc"} />
                  </button>
                </th>
                <th className="whitespace-nowrap px-4 py-3 text-center align-middle text-sm font-semibold text-ui-slate">Ações</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((item) => (
                <tr key={item.id} className="border-b border-ui-wash transition-colors duration-200 last:border-b-0 hover:bg-brand-soft-alt motion-reduce:transition-none">
                  <td className="px-4 py-3 align-middle">
                    <div className="flex min-w-0 items-center gap-3">
                      <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-[10px] bg-brand-tint text-brand-cta" aria-hidden>
                        <conceptIcon.category className="h-[18px] w-[18px]" strokeWidth={1.75} />
                      </span>
                      <span className="min-w-0 truncate text-sm font-medium text-ui-slate-deep">
                        {(item.codigo_referencia || "").trim() || <EmptyMark />}
                      </span>
                    </div>
                  </td>
                  <td className="px-4 py-3 align-middle">
                    <span className="block truncate font-semibold leading-5 text-ui-ink">{item.name}</span>
                  </td>
                  <td className="whitespace-nowrap px-4 py-3 text-center align-middle">
                    <div className="inline-flex justify-center gap-1.5">
                      <ActionTip label="Visualizar">
                        <Button asChild variant="outline" className={moduleIconClass}>
                          <Link to={`/categories/${classificationId}/values/${item.id}`} aria-label={`Visualizar ${item.name}`}>
                            <Eye className="h-4 w-4" strokeWidth={1.75} />
                          </Link>
                        </Button>
                      </ActionTip>
                      {canEdit ? (
                        <ActionTip label="Editar">
                          <Button asChild variant="outline" className={moduleIconClass}>
                            <Link to={`/categories/${classificationId}/values/${item.id}/edit`} aria-label={`Editar ${item.name}`}>
                              <Pencil className="h-4 w-4" strokeWidth={1.75} />
                            </Link>
                          </Button>
                        </ActionTip>
                      ) : null}
                      {canEdit ? (
                        <ActionTip label="Excluir">
                          <Button type="button" variant="outline" className={moduleDangerIconClass} aria-label={`Excluir ${item.name}`} onClick={() => setPending(item)}>
                            <Trash2 className="h-4 w-4" strokeWidth={1.75} />
                          </Button>
                        </ActionTip>
                      ) : null}
                    </div>
                  </td>
                </tr>
              ))}
              {rows.length === 0 ? (
                <tr>
                  <td className="px-4 py-10 text-center text-sm text-ui-slate" colSpan={2}>
                    {list.loading ? <span className="inline-flex w-full justify-center"><Spinner /></span> : "Nenhum valor."}
                  </td>
                </tr>
              ) : null}
            </tbody>
          </table>
        </div>
        <div className="border-t border-ui-wash px-4 py-3">
          <ListPager page={list.page} pageSize={list.pageSize} total={list.total} onPage={list.setPage} onPageSize={list.setPageSize} tone="module" />
        </div>
      </div>
      <ConfirmDeleteDialog
        open={pending !== null}
        title={pending ? `Excluir ${pending.name}?` : "Excluir?"}
        description="Este valor sai da lista."
        detail={pending?.name}
        onClose={() => setPending(null)}
        onConfirm={remove}
      />
    </div>
  )
}

export function CategoryValueFormPage({ mode }: { mode: "new" | "edit" | "view" }) {
  const params = useParams()
  const navigate = useNavigate()
  const canEdit = canOperate(useAuthStore((state) => state.user?.role))
  const classificationId = Number(params.id)
  const valueId = Number(params.valueId)
  const backTo = `/categories/${classificationId}`
  const [name, setName] = useState("")
  const [codigoReferencia, setCodigoReferencia] = useState("")
  const [loaded, setLoaded] = useState(mode === "new")

  useEffect(() => {
    if (!Number.isInteger(classificationId) || classificationId <= 0) {
      navigate("/structure?tab=categories", { replace: true })
      return
    }
    if (mode !== "view" && !canEdit) navigate(backTo, { replace: true })
  }, [canEdit, mode, classificationId, backTo, navigate])

  useEffect(() => {
    if (mode === "new") return
    let active = true
    setLoaded(false)
    getRecord<NamedRecord & { category_id?: number }>("/category-values", valueId)
      .then((row) => {
        if (!active) return
        if (row.category_id != null && row.category_id !== classificationId) {
          navigate(backTo, { replace: true })
          return
        }
        setName(row.name || "")
        setCodigoReferencia(row.codigo_referencia || "")
        setLoaded(true)
      })
      .catch((caught: unknown) => {
        if (!active) return
        toastError(caught instanceof Error ? caught.message : "Não foi possível carregar.")
        setLoaded(true)
      })
    return () => {
      active = false
    }
  }, [mode, valueId, classificationId])

  async function onSubmit(event: FormEvent) {
    event.preventDefault()
    const next = name.trim()
    if (!next) return
    const code = codigoReferencia.trim() || null
    try {
      if (mode === "new") {
        await createRecord("/category-values", { category_id: classificationId, name: next, codigo_referencia: code })
      } else {
        await updateRecord("/category-values", valueId, { name: next, codigo_referencia: code })
      }
      navigate(backTo)
    } catch {
      // O interceptor já avisou o erro.
    }
  }

  if (mode !== "new" && !loaded) {
    return (
      <div className="w-full min-w-0 space-y-5">
        <BackLink to={backTo} appearance="detail" />
        <section className={cn(moduleCardClass, "flex min-h-[280px] w-full flex-col items-center justify-center gap-3")} role="status" aria-live="polite">
          <Spinner label="Carregando o valor" className="h-8 w-8 text-brand-cta" />
          <p className="text-sm font-medium text-ui-slate">Carregando o valor</p>
        </section>
      </div>
    )
  }

  return (
    <div className="w-full min-w-0 space-y-5">
      <BackLink to={backTo} appearance="detail" />
      <section className={cn(moduleCardClass, "w-full space-y-5")}>
        <div className="flex items-center gap-3">
          <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-brand-cta/10 text-brand-cta" aria-hidden>
            <conceptIcon.category className="h-5 w-5" strokeWidth={1.75} />
          </span>
          <div className="min-w-0">
            <h2 className="text-lg font-semibold text-ui-ink">{mode === "view" ? name || "Valor" : mode === "new" ? "Novo valor" : "Editar valor"}</h2>
            <p className="text-sm text-ui-slate">{mode === "view" ? "Valor" : mode === "new" ? "Informe o nome do valor." : "Atualize o nome do valor."}</p>
          </div>
        </div>
        {mode === "view" ? (
          <>
            <RecordField icon={conceptIcon.category} label="Código de Referência">
              {codigoReferencia.trim() ? codigoReferencia : <EmptyMark />}
            </RecordField>
            <RecordField icon={conceptIcon.category} label="Nome" wide>
              {name.trim() ? name : <EmptyMark />}
            </RecordField>
          </>
        ) : (
        <ActionForm className="space-y-5" onSubmit={onSubmit}>
          <div className="space-y-2">
            <Label className={moduleLabelClass} htmlFor="classification-value-codigo">Código de Referência</Label>
            <Input id="classification-value-codigo" className={moduleFieldClass} value={codigoReferencia} onChange={(event) => setCodigoReferencia(event.target.value)} maxLength={64} />
          </div>
          <div className="space-y-2">
            <Label className={moduleLabelClass} htmlFor="classification-value-name">Nome</Label>
            <Input id="classification-value-name" className={moduleFieldClass} required value={name} onChange={(event) => setName(event.target.value)} />
          </div>
          <div className="flex justify-end border-t border-ui-wash pt-5">
            <Button type="submit" className={modulePrimaryClass}>
              <Save className="h-4 w-4" />
              Salvar
            </Button>
          </div>
        </ActionForm>
        )}
      </section>
    </div>
  )
}

export function EntityRecordPage({ catalog, mode }: { catalog: string; mode: "new" | "edit" | "view" }) {
  const entry = catalogs[catalog]
  const params = useParams()
  const [searchParams] = useSearchParams()
  const navigate = useNavigate()
  const canEdit = canOperate(useAuthStore((state) => state.user?.role))
  const id = Number(params.id)
  const [form, setForm] = useState<Record<string, string>>(() => blankForm(entry.fields))
  const [options, setOptions] = useState<Record<string, { value: string; label: string }[]>>({})
  const [title, setTitle] = useState(entry.newLabel)
  const [loaded, setLoaded] = useState(mode === "new")
  const [optionsReady, setOptionsReady] = useState(false)

  useEffect(() => {
    if (mode !== "view" && !canEdit) {
      navigate(mode === "new" ? entry.backTo : `${entry.path}/${id}`, { replace: true })
    }
  }, [mode, canEdit, id])

  useEffect(() => {
    if (catalog === "journeys") return
    let active = true
    setOptionsReady(false)
    Promise.all(
      entry.fields.map(async (field) => {
        const loaded = field.loadOptions ? await field.loadOptions() : field.options || []
        return [field.name, loaded] as const
      }),
    )
      .then((pairs) => {
        if (!active) return
        setOptions(Object.fromEntries(pairs))
        setOptionsReady(true)
      })
      .catch(() => {
        if (!active) return
        setOptions({})
        setOptionsReady(true)
      })
    if (mode === "new") {
      const next = blankForm(entry.fields)
      const requestedKind = searchParams.get("kind") || ""
      const kindField = entry.fields.find((field) => field.name === "kind")
      if (requestedKind && kindField?.options?.some((option) => option.value === requestedKind)) next.kind = requestedKind
      setForm(next)
      setTitle(entry.newLabel)
      setLoaded(true)
      return () => {
        active = false
      }
    }
    setLoaded(false)
    getRecord<NamedRecord>(entry.path, id)
      .then((row) => {
        if (!active) return
        const next = blankForm(entry.fields)
        for (const field of entry.fields) {
          const value = row[field.name as keyof NamedRecord]
          if (field.type === "checkbox") {
            next[field.name] = value === false ? "false" : "true"
          } else {
            next[field.name] = value === null || value === undefined ? "" : String(value)
          }
        }
        setForm(next)
        setTitle(mode === "edit" ? entry.editTitle : row.name)
        setLoaded(true)
      })
      .catch((caught: unknown) => {
        if (!active) return
        toastError(caught instanceof Error ? caught.message : "Não foi possível carregar.")
        setLoaded(true)
      })
    return () => {
      active = false
    }
  }, [catalog, mode, id, searchParams])

  if (catalog === "journeys") return <JourneyRecordPage mode={mode} />

  function shown(field: CatalogField) {
    const raw = form[field.name] ?? ""
    if (field.type === "select") {
      return options[field.name]?.find((option) => option.value === raw)?.label || <EmptyMark />
    }
    if (field.type === "checkbox") return raw === "false" ? "Inativo" : "Ativo"
    if (field.type === "date") return raw ? showDate(raw) : <EmptyMark />
    return raw.trim() ? raw : <EmptyMark />
  }

  async function onSubmit(event: FormEvent) {
    event.preventDefault()
    const body = bodyFrom(entry.fields, form, entry.kind)
    try {
      if (mode === "new") {
        await createRecord(entry.path, body)
      } else {
        await updateRecord(entry.path, id, body)
      }
      navigate(entry.backTo)
    } catch {
      // O interceptor já avisou o erro.
    }
  }

  if (catalog === "jobs" || catalog === "categories") {
    const Icon = catalog === "jobs" ? conceptIcon.job : conceptIcon.category
    const noun = catalog === "jobs" ? "função" : "categoria"
    const article = "a"
    if (mode !== "new" && !loaded) {
      return (
        <div className="w-full min-w-0 space-y-5">
          <BackLink to={entry.backTo} appearance="detail" />
          <section className={cn(moduleCardClass, "flex min-h-[280px] w-full flex-col items-center justify-center gap-3")} role="status" aria-live="polite">
            <Spinner label={`Carregando ${article} ${noun}`} className="h-8 w-8 text-brand-cta" />
            <p className="text-sm font-medium text-ui-slate">Carregando {article} {noun}</p>
          </section>
        </div>
      )
    }
    const heading = mode === "view" ? title : mode === "new" ? entry.newLabel : entry.editTitle
    const subtitle = mode === "view" ? (catalog === "jobs" ? "Função" : "Categoria") : mode === "new" ? `Informe o nome d${article} ${noun}.` : `Atualize o nome d${article} ${noun}.`
    const valuesOnPage = catalog === "categories" && mode === "view"
    return (
      <div className="w-full min-w-0 space-y-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <BackLink to={entry.backTo} appearance="detail" />
          {valuesOnPage && canEdit ? (
            <Button asChild className={cn(modulePrimaryClass, "shrink-0")}>
              <Link to={`/categories/${id}/values/new`}>
                <Plus className="h-4 w-4" />
                Novo valor
              </Link>
            </Button>
          ) : null}
        </div>
        <section className={cn(moduleCardClass, "w-full space-y-5")}>
          <div className="flex items-center gap-3">
            <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-brand-cta/10 text-brand-cta" aria-hidden>
              <Icon className="h-5 w-5" strokeWidth={1.75} />
            </span>
            <div className="min-w-0">
              <h2 className="text-lg font-semibold text-ui-ink">{heading}</h2>
              <p className="text-sm text-ui-slate">{subtitle}</p>
            </div>
          </div>
          {mode === "view" ? (
            <RecordFacts fields={entry.fields} fallback={Icon} shown={shown} />
          ) : (
            <ActionForm className="space-y-5" onSubmit={onSubmit}>
              {entry.fields.map((field) => (
                <div key={field.name} className="space-y-2">
                  <Label className={moduleLabelClass} htmlFor={`${catalog}-${field.name}`}>
                    {field.label}
                  </Label>
                  <Input id={`${catalog}-${field.name}`} className={moduleFieldClass} required={field.required} value={form[field.name] ?? ""} onChange={(event) => setForm({ ...form, [field.name]: event.target.value })} />
                </div>
              ))}
              <div className="flex justify-end border-t border-ui-wash pt-5">
                <Button type="submit" className={modulePrimaryClass}>
                  <Save className="h-4 w-4" />
                  Salvar
                </Button>
              </div>
            </ActionForm>
          )}
        </section>
        {valuesOnPage ? <CategoryValues classificationId={id} canEdit={canEdit} /> : null}
      </div>
    )
  }

  if (catalog === "units" || catalog === "teams") {
    const Icon = catalog === "units" ? conceptIcon.unit : conceptIcon.team
    const noun = catalog === "units" ? "empresa" : "equipe"
    const article = "a"
    const possession = "da"
    if (mode !== "new" && !loaded) {
      return (
        <div className="w-full min-w-0 space-y-5">
          <BackLink to={entry.backTo} appearance="detail" />
          <section className={cn(moduleCardClass, "flex min-h-[280px] w-full flex-col items-center justify-center gap-3")} role="status" aria-live="polite">
            <Spinner label={`Carregando ${article} ${noun}`} className="h-8 w-8 text-brand-cta" />
            <p className="text-sm font-medium text-ui-slate">Carregando {article} {noun}</p>
          </section>
        </div>
      )
    }
    const heading = mode === "view" ? title : mode === "new" ? entry.newLabel : entry.editTitle
    const subtitle = mode === "view" ? noun.charAt(0).toUpperCase() + noun.slice(1) : mode === "new" ? `Informe os dados ${possession} ${noun}.` : `Atualize os dados ${possession} ${noun}.`
    return (
      <div className="w-full min-w-0 space-y-5">
        <BackLink to={entry.backTo} appearance="detail" />
        <section className={cn(moduleCardClass, "w-full space-y-5")}>
          <div className="flex items-center gap-3">
            <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-brand-cta/10 text-brand-cta" aria-hidden>
              <Icon className="h-5 w-5" strokeWidth={1.75} />
            </span>
            <div className="min-w-0">
              <h2 className="text-lg font-semibold text-ui-ink">{heading}</h2>
              <p className="text-sm text-ui-slate">{subtitle}</p>
            </div>
          </div>
          {mode === "view" ? (
            <RecordFacts fields={entry.fields} fallback={Icon} shown={shown} />
          ) : (
            <ActionForm className="space-y-5" onSubmit={onSubmit}>
              {entry.fields.map((field) => (
                <div key={field.name} className="space-y-2">
                  <Label className={moduleLabelClass} htmlFor={`${catalog}-${field.name}`}>
                    {field.label}
                  </Label>
                  {field.type === "select" ? (
                    <SiteSelect
                      id={`${catalog}-${field.name}`}
                      value={form[field.name] ?? ""}
                      placeholder="Selecione"
                      icon={conceptIcon.unit}
                      loading={!optionsReady}
                      required={field.required}
                      searchable
                      searchPath={field.searchPath}
                      searchPlaceholder={`Pesquisar ${field.label.toLocaleLowerCase("pt-BR")}`}
                      options={(options[field.name] || []).map((option) => ({ value: option.value, label: option.label }))}
                      onChange={(value) => setForm({ ...form, [field.name]: value })}
                    />
                  ) : (
                    <Input id={`${catalog}-${field.name}`} className={moduleFieldClass} required={field.required} value={form[field.name] ?? ""} onChange={(event) => setForm({ ...form, [field.name]: event.target.value })} />
                  )}
                </div>
              ))}
              <div className="flex justify-end border-t border-ui-wash pt-5">
                <Button type="submit" className={modulePrimaryClass}>
                  <Save className="h-4 w-4" />
                  Salvar
                </Button>
              </div>
            </ActionForm>
          )}
        </section>
      </div>
    )
  }

  const labor = catalog === "norms" || catalog === "holidays" || catalog === "reasons"
  if (labor) {
    const meta = {
      norms: { icon: conceptIcon.norm, noun: "norma", article: "a", newLead: "Informe o sindicato, o tipo e a observação.", editLead: "Atualize a norma." },
      holidays: { icon: conceptIcon.holiday, noun: "feriado", article: "o", newLead: "Informe os dados do feriado.", editLead: "Atualize os dados do feriado." },
      reasons: { icon: conceptIcon.reason, noun: "motivo", article: "o", newLead: "Informe o nome e onde o motivo é usado.", editLead: "Atualize o motivo." },
    }[catalog]
    const Icon = meta.icon
    if (mode !== "new" && !loaded) {
      return (
        <div className="w-full min-w-0 space-y-5">
          <BackLink to={entry.backTo} appearance="detail" />
          <section className={cn(moduleCardClass, "flex min-h-[280px] w-full flex-col items-center justify-center gap-3")} role="status" aria-live="polite">
            <Spinner label={`Carregando ${meta.article} ${meta.noun}`} className="h-8 w-8 text-brand-cta" />
            <p className="text-sm font-medium text-ui-slate">Carregando {meta.article} {meta.noun}</p>
          </section>
        </div>
      )
    }
    const heading = mode === "view" ? title : mode === "new" ? entry.newLabel : entry.editTitle
    const subtitle = mode === "view" ? meta.noun.charAt(0).toUpperCase() + meta.noun.slice(1) : mode === "new" ? meta.newLead : meta.editLead
    function dateControl(field: CatalogField) {
      return <DatePickerField id={`${catalog}-${field.name}`} label={field.label} value={form[field.name] ?? ""} required={field.required} onChange={(value) => setForm({ ...form, [field.name]: value })} />
    }
    function textControl(field: CatalogField) {
      if (field.type === "select") {
        return (
          <div className="space-y-2">
            <Label className={moduleLabelClass} htmlFor={`${catalog}-${field.name}`}>{field.label}</Label>
            <SiteSelect
              id={`${catalog}-${field.name}`}
              value={form[field.name] ?? ""}
              placeholder="Selecione"
              icon={field.name === "kind" ? conceptIcon.reason : conceptIcon.unit}
              loading={!optionsReady}
              required={field.required}
              searchable={Boolean(field.searchPath)}
              searchPath={field.searchPath}
              searchPlaceholder={`Pesquisar ${field.label.toLocaleLowerCase("pt-BR")}`}
              options={[...(field.required ? [] : [{ value: "", label: "Selecione" }]), ...(options[field.name] || [])]}
              onChange={(value) => setForm({ ...form, [field.name]: value })}
            />
          </div>
        )
      }
      if (field.type === "checkbox") {
        return (
          <div className="space-y-2">
            <Label className={moduleLabelClass} htmlFor={`${catalog}-${field.name}`}>{field.label}</Label>
            <SiteSelect
              id={`${catalog}-${field.name}`}
              value={form[field.name] ?? "true"}
              icon={CircleCheck}
              options={[
                { value: "true", label: "Ativo" },
                { value: "false", label: "Inativo" },
              ]}
              onChange={(value) => setForm({ ...form, [field.name]: value })}
            />
          </div>
        )
      }
      if (field.type === "textarea") {
        return (
          <div className="space-y-2">
            <Label className={moduleLabelClass} htmlFor={`${catalog}-${field.name}`}>{field.label}</Label>
            <textarea id={`${catalog}-${field.name}`} className={cn(moduleTextClass, "min-h-[100px]")} value={form[field.name] ?? ""} onChange={(event) => setForm({ ...form, [field.name]: event.target.value })} />
          </div>
        )
      }
      if (field.type === "date") return dateControl(field)
      if (field.type === "duration") {
        return (
          <div className="space-y-2">
            <Label className={moduleLabelClass} htmlFor={`${catalog}-${field.name}`}>{field.label}</Label>
            <DurationField id={`${catalog}-${field.name}`} className={moduleFieldClass} required={field.required} value={form[field.name] ?? ""} onValueChange={(value) => setForm({ ...form, [field.name]: value })} />
          </div>
        )
      }
      if (field.type === "time" || field.type === "number") {
        return (
          <div className="space-y-2">
            <Label className={moduleLabelClass} htmlFor={`${catalog}-${field.name}`}>{field.label}</Label>
            <Input
              id={`${catalog}-${field.name}`}
              type={field.type}
              inputMode={field.type === "number" ? "numeric" : undefined}
              min={field.min}
              max={field.max}
              step={field.type === "time" ? 60 : 1}
              required={field.required}
              className={moduleFieldClass}
              value={form[field.name] ?? ""}
              onChange={(event) => {
                const value = field.type === "number" ? event.target.value.replace(/\D/g, "") : event.target.value
                setForm({ ...form, [field.name]: value })
              }}
            />
          </div>
        )
      }
      return (
        <div className="space-y-2">
          <Label className={moduleLabelClass} htmlFor={`${catalog}-${field.name}`}>{field.label}</Label>
          <Input id={`${catalog}-${field.name}`} className={moduleFieldClass} required={field.required} value={form[field.name] ?? ""} onChange={(event) => setForm({ ...form, [field.name]: event.target.value })} />
        </div>
      )
    }
    const controls: ReactNode[] = []
    for (let index = 0; index < entry.fields.length; index += 1) {
      const field = entry.fields[index]
      const next = entry.fields[index + 1]
      const paired = next != null && (((field.type === "date" || field.type === "time" || field.type === "number") && next.type === field.type) || (field.type === "number" && next.type === "duration"))
      if (paired) {
        const control = field.type === "date" ? dateControl : textControl
        controls.push(
          <div key={field.name} className="grid grid-cols-1 gap-4 sm:grid-cols-2">
            {control(field)}
            {control(next)}
          </div>,
        )
        index += 1
        continue
      }
      controls.push(<div key={field.name}>{textControl(field)}</div>)
    }
    return (
      <div className="w-full min-w-0 space-y-5">
        <BackLink to={entry.backTo} appearance="detail" />
        <section className={cn(moduleCardClass, "w-full space-y-5")}>
          <div className="flex items-center gap-3">
            <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-brand-cta/10 text-brand-cta" aria-hidden>
              <Icon className="h-5 w-5" strokeWidth={1.75} />
            </span>
            <div className="min-w-0">
              <h2 className="text-lg font-semibold text-ui-ink">{heading}</h2>
              <p className="text-sm text-ui-slate">{subtitle}</p>
            </div>
          </div>
          {mode === "view" ? (
            <RecordFacts fields={entry.fields} fallback={Icon} shown={shown} />
          ) : (
            <ActionForm className="space-y-5" onSubmit={onSubmit}>
              {controls}
              <div className="flex justify-end border-t border-ui-wash pt-5">
                <Button type="submit" className={modulePrimaryClass}>
                  <Save className="h-4 w-4" />
                  Salvar
                </Button>
              </div>
            </ActionForm>
          )}
        </section>
      </div>
    )
  }

  return null
}
