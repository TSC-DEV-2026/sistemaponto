import { History, Trash2, Plus, Pencil } from "lucide-react"
import { FormEvent, useEffect, useState } from "react"

import { ActionForm } from "@/components/ui/action-form"
import { ActionTip } from "@/components/ui/action-tip"
import { Button } from "@/components/ui/button"
import { DatePickerField } from "@/components/ui/date-picker-field"
import { SiteSelect } from "@/components/ui/site-select"
import { TimePickerField } from "@/components/ui/time-picker-field"
import { EmployeeCombobox } from "@/components/workforce/employee-combobox"
import { Label } from "@/components/ui/label"
import { ListPlaceholder } from "@/components/ui/list-placeholder"
import { fieldClass } from "@/components/workforce/CatalogPanel"
import { moduleCardClass, moduleDangerIconClass, moduleLabelClass, modulePrimaryClass, moduleQuietClass, moduleTextClass } from "@/components/workforce/module-visual"
import { ListPager, usePagedList } from "@/components/workforce/list-controls"
import { DocumentLink } from "@/components/workforce/TimeOffFields"
import { expectedClocksForDay } from "@/pages/workforce/journey"
import { createRecord, getRecord, listRecords, type Employee, type NamedRecord, type Punch, type Vigency } from "@/services/workforce.service"
import { toastError } from "@/store/toast.store"
import { cn } from "@/utils/cn"
import { brazilMoment, punchOrigin, showClock, showDateTime } from "@/utils/labels"

export function momentsOf(day: string, times: string[]) {
  const filled = times.map((item) => item.trim()).filter(Boolean)
  if (!day || filled.length === 0) {
    throw new Error("Informe o dia e ao menos uma marcação.")
  }
  return filled.map((time) => brazilMoment(day, time))
}

export async function punchesOnDay(employeeId: number, day: string) {
  const found: Punch[] = []
  let page = 1
  for (;;) {
    const result = await listRecords<Punch>("/punches", {
      employee_id: employeeId,
      starts_on: day,
      ends_on: day,
      page,
      limit: 100,
      fields: "id,employee_id,occurred_at,source,valid,reason_id,note,voided_at,channel,created_at,qr_url,selfie_url,face_url",
    })
    found.push(...result.items)
    if (result.items.length === 0 || page * 100 >= result.total || page >= 8) break
    page += 1
  }
  return found.sort((left, right) => left.occurred_at.localeCompare(right.occurred_at))
}

export function clocksFromPunches(rows: Punch[]) {
  return rows.filter((item) => item.valid).map((item) => showClock(item.occurred_at)).filter(Boolean)
}

export function DayTimesFields({
  dayId,
  day,
  times,
  onDay,
  onTimes,
  tone = "plain",
  lockDay = false,
}: {
  dayId: string
  day: string
  times: string[]
  onDay: (value: string) => void
  onTimes: (value: string[]) => void
  tone?: "plain" | "module"
  lockDay?: boolean
}) {
  function changeTime(index: number, value: string) {
    onTimes(times.map((item, position) => (position === index ? value : item)))
  }

  function insertAfter(index: number) {
    if (times.length >= 20) return
    onTimes([...times.slice(0, index + 1), "", ...times.slice(index + 1)])
  }

  function removeAt(index: number) {
    onTimes(times.filter((_, position) => position !== index))
  }

  const module = tone === "module"

  return (
    <>
      {lockDay ? null : module ? (
        <DatePickerField id={dayId} label="Dia" value={day} onChange={onDay} required />
      ) : (
        <div className="space-y-2">
          <Label htmlFor={dayId}>Dia</Label>
          <input id={dayId} className={fieldClass} type="date" value={day} onChange={(event) => onDay(event.target.value)} required />
        </div>
      )}
      <div className="space-y-2">
        <Label className={module ? moduleLabelClass : undefined}>Marcações do dia</Label>
        {times.map((time, index) => (
          <div key={index} className={cn("flex min-w-0 items-center gap-2", module && "flex-col gap-2 lg:flex-row")}>
            <div className="min-w-0 flex-1">
              <TimePickerField id={`${dayId}-time-${index}`} value={time} inputLabel={`Marcação ${index + 1}`} onChange={(value) => changeTime(index, value)} />
            </div>
            <div className="flex shrink-0 items-center gap-2">
              {times.length < 20 ? (
                <ActionTip label="Incluir abaixo">
                  <Button
                    type="button"
                    variant="outline"
                    className={cn(module ? moduleQuietClass : undefined, module && "h-12 w-12")}
                    aria-label="Incluir marcação abaixo"
                    onClick={() => insertAfter(index)}
                  >
                    <Plus className="h-4 w-4" />
                  </Button>
                </ActionTip>
              ) : null}
              {times.length > 0 ? (
                <ActionTip label="Remover">
                  <Button
                    type="button"
                    variant="outline"
                    className={cn(
                      module ? moduleDangerIconClass : undefined,
                      module && "h-12 w-12",
                      !module && "hover:border-[rgb(var(--danger)/0.4)] hover:bg-[rgb(var(--danger)/0.08)] hover:text-danger",
                    )}
                    aria-label="Remover"
                    onClick={() => removeAt(index)}
                  >
                    <Trash2 className="h-4 w-4" />
                  </Button>
                </ActionTip>
              ) : null}
            </div>
          </div>
        ))}
        {times.length < 20 ? (
          <Button type="button" variant="outline" className={module ? moduleQuietClass : undefined} size={module ? undefined : "sm"} onClick={() => onTimes([...times, ""])}>
            <Plus className="h-4 w-4" />
            Incluir horário
          </Button>
        ) : null}
      </div>
    </>
  )
}

export function PunchCorrectionForm({
  employees = [],
  employeeId,
  onSaved,
  appearance = "plain",
  fixedDay,
  formId,
  guard,
}: {
  employees?: Employee[]
  employeeId?: number
  onSaved: () => Promise<void>
  appearance?: "plain" | "module"
  fixedDay?: string
  formId?: string
  guard?: (day: string) => string
}) {
  const [selected, setSelected] = useState("")
  const [day, setDay] = useState(fixedDay || "")
  const [times, setTimes] = useState<string[]>([])
  const [expected, setExpected] = useState<string[]>([])
  const [reasonId, setReasonId] = useState("")
  const [reasons, setReasons] = useState<NamedRecord[]>([])
  const [note, setNote] = useState("")
  const chosenDay = fixedDay || day
  const chosenEmployee = employeeId ?? (selected ? Number(selected) : undefined)
  const blocked = guard?.(chosenDay) || ""

  useEffect(() => {
    let active = true
    listRecords<NamedRecord>("/reasons", { page: 1, limit: 100, kind: "adjustment", active: true })
      .then((page) => {
        if (active) setReasons(page.items)
      })
      .catch(() => {
        if (active) setReasons([])
      })
    return () => {
      active = false
    }
  }, [])

  useEffect(() => {
    let active = true
    if (!chosenEmployee || !chosenDay) {
      setTimes([])
      setExpected([])
      return
    }
    punchesOnDay(chosenEmployee, chosenDay)
      .then((rows) => {
        if (!active) return
        setTimes(clocksFromPunches(rows))
      })
      .catch(() => {
        if (active) setTimes([])
      })
    return () => {
      active = false
    }
  }, [chosenEmployee, chosenDay])

  useEffect(() => {
    let active = true
    if (!chosenEmployee || !chosenDay) {
      setExpected([])
      return
    }
    listRecords<Vigency>("/employee-vigencies", { page: 1, limit: 100, employee_id: chosenEmployee, kind: "journey" })
      .then(async (page) => {
        if (!active) return
        const journeyLink = page.items.find((item) => item.kind === "journey" && item.valid_to === null)
        if (!journeyLink?.reference_id || !journeyLink.valid_from) {
          setExpected([])
          return
        }
        const journey = await getRecord<NamedRecord>("/journeys", journeyLink.reference_id)
        if (!active) return
        setExpected(
          expectedClocksForDay({
            day: chosenDay,
            kind: journey?.kind,
            days: journey?.days,
            validFrom: journeyLink.valid_from,
            cycleDay: journeyLink.cycle_day,
          }),
        )
      })
      .catch(() => {
        if (active) setExpected([])
      })
    return () => {
      active = false
    }
  }, [chosenEmployee, chosenDay])

  async function onSubmit(event: FormEvent) {
    event.preventDefault()
    if (blocked) {
      toastError(blocked)
      return
    }
    if (reasons.length > 0 && !reasonId) {
      toastError("Selecione o motivo.")
      return
    }
    const filled = times.map((item) => item.trim()).filter(Boolean)
    if (filled.length % 2 !== 0) {
      toastError("Informe as marcações em pares. Cada entrada precisa de uma saída.")
      return
    }
    if (!chosenDay || filled.length === 0) {
      toastError("Informe o dia e ao menos uma marcação.")
      return
    }
    try {
      await createRecord("/punches/corrections", {
        employee_id: employeeId ?? Number(selected),
        punches: momentsOf(chosenDay, times),
        reason_id: reasonId ? Number(reasonId) : null,
        note: note.trim() || null,
      })
      setTimes([])
      setReasonId("")
      setNote("")
      await onSaved()
    } catch {
      return
    }
  }

  const module = appearance === "module"

  return (
    <ActionForm id={formId} className={formId ? "space-y-5" : module ? cn(moduleCardClass, "space-y-5") : "grid gap-3 rounded-md border border-border bg-card p-3"} onSubmit={onSubmit}>
      {expected.length > 0 ? (
        <p className={module ? "rounded-xl border border-dashed border-ui-line-soft bg-ui-paper px-4 py-3 text-sm text-brand-ink" : "rounded-md border border-dashed border-border bg-muted/40 px-3 py-2 text-sm"}>
          <span className="font-semibold">Pontos esperados: </span>
          <span className="tabular-nums">{expected.join(" · ")}</span>
        </p>
      ) : null}
      <p className={module ? "text-sm leading-6 text-brand-muted" : "text-sm text-muted-foreground"}>A correção substitui as marcações que valem neste dia. Outra correção substitui a anterior. O registro original pode ser restaurado em Ver detalhes.</p>
      {employeeId == null ? (
        <div className="space-y-2">
          <Label className={module ? moduleLabelClass : undefined} htmlFor="correction-employee">
            Funcionário
          </Label>
          <EmployeeCombobox id="correction-employee" value={selected} employees={employees} emptyLabel="Selecione" required onChange={setSelected} />
        </div>
      ) : null}
      <DayTimesFields dayId="correction-day" day={chosenDay} times={times} onDay={setDay} onTimes={setTimes} tone={module ? "module" : "plain"} lockDay={Boolean(fixedDay)} />
      <div className="space-y-2">
        <Label className={module ? moduleLabelClass : undefined} htmlFor="correction-reason">
          Motivo
        </Label>
        <SiteSelect
          id="correction-reason"
          value={reasonId}
          searchable
          searchPath="/reasons"
          searchParams={{ kind: "adjustment", active: true }}
          searchPlaceholder="Pesquisar motivo"
          placeholder="Selecione"
          className={module ? "h-12 w-full shadow-none hover:shadow-none focus-visible:shadow-none" : "w-full"}
          options={reasons.map((reason) => ({ value: String(reason.id), label: reason.name }))}
          onChange={setReasonId}
        />
      </div>
      <div className="space-y-2">
        <Label className={module ? moduleLabelClass : undefined} htmlFor="correction-note">
          Observação
        </Label>
        <textarea id="correction-note" className={moduleTextClass} value={note} onChange={(event) => setNote(event.target.value)} />
      </div>
      {formId ? null : (
        <Button type="submit" className={module ? modulePrimaryClass : undefined} disabled={Boolean(blocked)}>
          <Pencil className="h-4 w-4" />
          Corrigir o dia
        </Button>
      )}
    </ActionForm>
  )
}

function momentParts(value: string | null | undefined) {
  if (!value) return { day: "Não informado", time: "Sem registro" }
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return { day: showDateTime(value), time: "Não informado" }
  return { day: date.toLocaleDateString("pt-BR", { timeZone: "America/Sao_Paulo" }), time: showClock(value) }
}

function punchExtra(item: Punch) {
  const bits = [
    item.channel === "online" ? "online" : item.channel === "offline" ? "offline" : "",
    item.note || "",
    item.voided_at ? `deixou de valer em ${showDateTime(item.voided_at)}` : "",
  ].filter(Boolean)
  return bits.join(" · ")
}

export function PunchLists({ employeeId, employees = [], reloadKey = 0, appearance }: { employeeId?: number; employees?: Employee[]; reloadKey?: number; appearance?: "module" }) {
  const [person, setPerson] = useState(employeeId ? String(employeeId) : "")
  const chosen = employeeId ?? (person ? Number(person) : undefined)
  const scope = chosen ? { employee_id: chosen } : {}
  const current = usePagedList<Punch>("/punches", { ...scope, valid: true }, true, reloadKey)
  const history = usePagedList<Punch>("/punches", { ...scope, valid: false }, true, reloadKey)
  const employeeName = employees.length > 0 ? (id: number) => employees.find((item) => item.id === id)?.full_name || String(id) : undefined

  if (appearance === "module") {
    return (
      <div className="space-y-4">
        <section className="min-w-0 rounded-xl border border-ui-line-soft bg-white p-5 shadow-[0_8px_24px_rgb(var(--ui-shadow)/0.04)] sm:p-6">
          <div>
            <h2 className="text-lg font-semibold text-brand-ink">Marcações</h2>
            <p className="mt-1 text-sm text-brand-quiet">Consulte as marcações que valem.</p>
          </div>
          {employeeId ? null : (
            <div className="mt-[18px] w-full space-y-2">
              <Label className="text-sm font-semibold text-ui-heading" htmlFor="punch-employee">
                Funcionário
              </Label>
              <EmployeeCombobox id="punch-employee" value={person} employees={employees} onChange={setPerson} />
            </div>
          )}
          <h3 className="mt-6 text-sm font-semibold text-brand-ink">Marcações que valem</h3>
          <PunchTable className="mt-3" empty="Nenhuma marcação válida." loading={current.loading} punches={current.items} employeeName={employeeName} />
          {current.total > 0 ? (
            <div className="mt-4 border-t border-ui-panel pt-4">
              <ListPager page={current.page} pageSize={current.pageSize} total={current.total} onPage={current.setPage} onPageSize={current.setPageSize} tone="module" />
            </div>
          ) : null}
        </section>
        <section className="min-w-0 rounded-xl border border-ui-line-soft bg-white p-5 shadow-[0_8px_24px_rgb(var(--ui-shadow)/0.04)] sm:p-6">
          <h2 className="text-base font-semibold text-brand-ink">Histórico — deixaram de valer</h2>
          <PunchTable className="mt-4" empty="Nenhuma marcação antiga." loading={history.loading} punches={history.items} employeeName={employeeName} quietEmpty />
          {history.total > 0 ? (
            <div className="mt-4 border-t border-ui-panel pt-4">
              <ListPager page={history.page} pageSize={history.pageSize} total={history.total} onPage={history.setPage} onPageSize={history.setPageSize} tone="module" />
            </div>
          ) : null}
        </section>
      </div>
    )
  }

  return (
    <div className="space-y-4">
      {employeeId ? null : (
        <div className="space-y-2">
          <Label htmlFor="punch-employee">Funcionário</Label>
          <EmployeeCombobox id="punch-employee" value={person} employees={employees} emptyLabel="Todos" onChange={setPerson} />
        </div>
      )}
      <PunchGroup title="Marcações que valem" empty="Nenhuma marcação válida." loading={current.loading} punches={current.items} employeeName={employeeName} />
      <ListPager page={current.page} pageSize={current.pageSize} total={current.total} onPage={current.setPage} onPageSize={current.setPageSize} />
      <PunchGroup title="Histórico — deixaram de valer" empty="Nenhuma marcação antiga." loading={history.loading} punches={history.items} employeeName={employeeName} />
      <ListPager page={history.page} pageSize={history.pageSize} total={history.total} onPage={history.setPage} onPageSize={history.setPageSize} />
    </div>
  )
}

function PunchTable({
  className,
  empty,
  loading,
  punches,
  employeeName,
  quietEmpty = false,
}: {
  className?: string
  empty: string
  loading: boolean
  punches: Punch[]
  employeeName?: (id: number) => string
  quietEmpty?: boolean
}) {
  if (punches.length === 0) {
    if (quietEmpty && !loading) {
      return (
        <div className={`${className || ""} flex items-center gap-3 rounded-xl border border-ui-line-soft px-4 py-4 text-sm text-brand-quiet`}>
          <History className="h-4 w-4 shrink-0" aria-hidden />
          <p>{empty}</p>
        </div>
      )
    }
    return (
      <ul className={className}>
        <ListPlaceholder loading={loading} empty={empty} className="rounded-xl border border-dashed border-ui-line-soft px-4 py-8 text-center" />
      </ul>
    )
  }
  return (
    <div className={`${className || ""} min-w-0 max-w-full overflow-x-auto rounded-xl border border-ui-line-soft`}>
      <table className="w-full min-w-[640px] table-fixed text-left text-sm">
        <colgroup>
          <col className="w-[38%]" />
          <col className="w-[18%]" />
          <col className="w-[16%]" />
          <col className="w-[28%]" />
        </colgroup>
        <thead className="bg-ui-paper text-brand-muted">
          <tr>
            <th className="px-4 py-3 font-medium">Funcionário</th>
            <th className="px-4 py-3 font-medium">Data</th>
            <th className="px-4 py-3 font-medium">Hora</th>
            <th className="px-4 py-3 font-medium">Origem</th>
          </tr>
        </thead>
        <tbody>
          {punches.map((item) => {
            const when = momentParts(item.occurred_at)
            const extra = punchExtra(item)
            const person = employeeName ? employeeName(item.employee_id) : String(item.employee_id)
            return (
              <tr key={item.id} className="border-t border-ui-panel">
                <td className="overflow-hidden px-4 py-3 align-middle text-brand-ink">
                  <span className="block truncate" title={person}>
                    {person}
                  </span>
                </td>
                <td className="whitespace-nowrap px-4 py-3 align-middle text-brand-muted">{when.day}</td>
                <td className="whitespace-nowrap px-4 py-3 align-middle font-semibold tabular-nums text-brand-ink">{when.time}</td>
                <td className="px-4 py-3 align-middle text-brand-quiet">
                  <div className="flex min-w-0 flex-wrap items-baseline gap-x-2 gap-y-0.5">
                    <span className="whitespace-nowrap font-medium text-ui-ink">{punchOrigin(item.source)}</span>
                    {extra ? <span className="min-w-0 text-xs text-brand-quiet">{extra}</span> : null}
                  </div>
                  {item.qr_url || item.selfie_url || item.face_url ? (
                    <span className="mt-1 flex flex-wrap gap-3">
                      <DocumentLink href={item.qr_url} label="Ver QR" />
                      <DocumentLink href={item.selfie_url} label="Ver foto" />
                      <DocumentLink href={item.face_url} label="Ver foto" />
                    </span>
                  ) : null}
                </td>
              </tr>
            )
          })}
        </tbody>
      </table>
    </div>
  )
}

function PunchGroup({
  title,
  empty,
  loading = false,
  punches,
  employeeName,
}: {
  title: string
  empty: string
  loading?: boolean
  punches: Punch[]
  employeeName?: (id: number) => string
}) {
  return (
    <section className="space-y-2">
      <h2 className="text-sm font-medium">{title}</h2>
      <ul className="divide-y divide-border rounded-lg border border-border bg-card">
        {punches.map((item) => (
          <li key={item.id} className="px-4 py-3 text-sm">
            {employeeName ? `${employeeName(item.employee_id)} · ` : ""}
            {showDateTime(item.occurred_at)} · {punchOrigin(item.source)}
            {item.channel === "online" ? " · online" : item.channel === "offline" ? " · offline" : ""}
            {item.note ? ` · ${item.note}` : ""}
            {item.voided_at ? ` · deixou de valer em ${showDateTime(item.voided_at)}` : ""}
            {item.qr_url || item.selfie_url || item.face_url ? (
              <span className="mt-1 flex flex-wrap gap-3">
                <DocumentLink href={item.qr_url} label="Ver QR" />
                <DocumentLink href={item.selfie_url} label="Ver foto" />
                <DocumentLink href={item.face_url} label="Ver foto" />
              </span>
            ) : null}
          </li>
        ))}
        {punches.length === 0 ? <ListPlaceholder loading={loading ?? false} empty={empty} /> : null}
      </ul>
    </section>
  )
}
