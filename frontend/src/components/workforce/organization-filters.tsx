import { Check, RotateCcw, X } from "lucide-react"
import { useEffect, useId, useRef, useState } from "react"
import { createPortal } from "react-dom"

import { Label } from "@/components/ui/label"
import { SiteSelect } from "@/components/ui/site-select"
import { CategoryFilterField } from "@/components/workforce/category-filter-drawer"
import { PlaceCombobox } from "@/components/workforce/place-combobox"
import { moduleLabelClass } from "@/components/workforce/module-visual"
import { loadCategories, type CategoryRecord } from "@/components/workforce/ClassificationFilter"
import { listRecords, type NamedRecord } from "@/services/workforce.service"
import { toastError } from "@/store/toast.store"
import { conceptIcon } from "@/utils/concept-icons"
import { cn } from "@/utils/cn"

const situationOptions = [
  { value: "", label: "Todas" },
  { value: "active", label: "Ativo" },
  { value: "dismissed", label: "Desligado" },
]

function alignTeams(current: number[], units: number[], added: number[], removed: number[], catalog: NamedRecord[]) {
  const removedIds = new Set(catalog.filter((item) => item.unit_id != null && removed.includes(item.unit_id)).map((item) => item.id))
  const addedIds = catalog.filter((item) => item.unit_id != null && added.includes(item.unit_id)).map((item) => item.id)
  const next = [...new Set([...current.filter((id) => !removedIds.has(id)), ...addedIds])]
  if (units.length === 0) return next
  const allowed = new Set(catalog.filter((item) => item.unit_id != null && units.includes(item.unit_id)).map((item) => item.id))
  return next.filter((id) => allowed.has(id))
}

function mergeRecords(current: NamedRecord[], extra: NamedRecord[]) {
  const pool = new Map(current.map((item) => [item.id, item]))
  for (const item of extra) pool.set(item.id, item)
  return [...pool.values()]
}

async function loadAll(path: string, params: Record<string, string | number> = {}) {
  const first = await listRecords<NamedRecord>(path, { page: 1, limit: 100, fields: "id,name,unit_id", ...params })
  const items = [...first.items]
  const pages = Math.ceil(first.total / 100)
  if (pages <= 1) return items
  const rest = await Promise.all(
    Array.from({ length: pages - 1 }, (_, index) =>
      listRecords<NamedRecord>(path, { page: index + 2, limit: 100, fields: "id,name,unit_id", ...params }),
    ),
  )
  for (const page of rest) items.push(...page.items)
  return items
}

export function useOrganizationFilters(enabled: boolean) {
  const [units, setUnits] = useState<NamedRecord[]>([])
  const [teams, setTeams] = useState<NamedRecord[]>([])
  const [jobs, setJobs] = useState<NamedRecord[]>([])
  const [journeys, setJourneys] = useState<NamedRecord[]>([])
  const [categories, setCategories] = useState<CategoryRecord[]>([])
  const [ready, setReady] = useState(false)
  const [unitIds, setUnitIds] = useState<number[]>([])
  const [teamIds, setTeamIds] = useState<number[]>([])
  const [jobIds, setJobIds] = useState<number[]>([])
  const [journeyIds, setJourneyIds] = useState<number[]>([])
  const [categoryValueIds, setCategoryValueIds] = useState<number[]>([])
  const [situation, setSituation] = useState("")
  const unitIdsRef = useRef<number[]>([])
  const teamsRef = useRef<NamedRecord[]>([])
  const request = useRef(0)

  useEffect(() => {
    if (!enabled) return
    let active = true
    setReady(false)
    Promise.all([
      listRecords<NamedRecord>("/units", { page: 1, limit: 100, fields: "id,name" }),
      listRecords<NamedRecord>("/teams", { page: 1, limit: 100, fields: "id,name,unit_id" }),
      listRecords<NamedRecord>("/jobs", { page: 1, limit: 100, fields: "id,name" }),
      listRecords<NamedRecord>("/journeys", { page: 1, limit: 100, fields: "id,name" }),
      loadCategories(),
    ])
      .then(([unitPage, teamPage, jobPage, journeyPage, categoryRows]) => {
        if (!active) return
        setUnits(unitPage.items)
        setTeams(teamPage.items)
        teamsRef.current = teamPage.items
        setJobs(jobPage.items)
        setJourneys(journeyPage.items)
        setCategories(categoryRows)
      })
      .catch((caught: unknown) => {
        if (active) toastError(caught instanceof Error ? caught.message : "Não foi possível carregar os filtros.")
      })
      .finally(() => {
        if (active) setReady(true)
      })
    return () => {
      active = false
    }
  }, [enabled])

  function reset() {
    request.current += 1
    unitIdsRef.current = []
    setUnitIds([])
    setTeamIds([])
    setJobIds([])
    setJourneyIds([])
    setCategoryValueIds([])
    setSituation("")
  }

  function changeUnits(next: number[]) {
    const ticket = ++request.current
    const previous = unitIdsRef.current
    const added = next.filter((id) => !previous.includes(id))
    const removed = previous.filter((id) => !next.includes(id))
    unitIdsRef.current = next
    setUnitIds(next)
    void (async () => {
      let catalog = teamsRef.current
      if (added.length > 0) {
        try {
          const pages = await Promise.all(added.map((id) => loadAll("/teams", { unit_id: id })))
          if (ticket !== request.current) return
          catalog = mergeRecords(catalog, pages.flat())
          teamsRef.current = catalog
          setTeams(catalog)
        } catch (caught: unknown) {
          if (ticket === request.current) toastError(caught instanceof Error ? caught.message : "Não foi possível carregar as equipes.")
        }
      }
      if (ticket !== request.current) return
      setTeamIds((current) => alignTeams(current, next, added, removed, teamsRef.current))
    })()
  }

  function changeTeams(next: number[]) {
    const unitsSelected = unitIdsRef.current
    if (unitsSelected.length === 0) {
      setTeamIds(next)
      return
    }
    const allowed = new Set(teamsRef.current.filter((item) => item.unit_id != null && unitsSelected.includes(item.unit_id)).map((item) => item.id))
    setTeamIds(next.filter((id) => allowed.has(id)))
  }

  const teamOptions = unitIds.length === 0 ? teams : teams.filter((item) => item.unit_id != null && unitIds.includes(item.unit_id))
  const params: Record<string, string> = {}
  if (unitIds.length) params.unit_id = unitIds.join(",")
  if (teamIds.length) params.team_id = teamIds.join(",")
  if (jobIds.length) params.job_id = jobIds.join(",")
  if (journeyIds.length) params.journey_id = journeyIds.join(",")
  if (categoryValueIds.length) params.category_value_id = categoryValueIds.join(",")
  if (situation) params.situation = situation
  const active = unitIds.length + teamIds.length + jobIds.length + journeyIds.length + categoryValueIds.length > 0 || situation !== ""
  const key = JSON.stringify(params)

  return {
    ready,
    active,
    key,
    params,
    reset,
    units,
    teamOptions,
    jobs,
    journeys,
    categories,
    unitIds,
    teamIds,
    jobIds,
    journeyIds,
    categoryValueIds,
    situation,
    changeUnits,
    changeTeams,
    setJobIds,
    setJourneyIds,
    setCategoryValueIds,
    setSituation,
  }
}

export function OrganizationFilterFields({
  idPrefix,
  filters,
  layout = "grid",
}: {
  idPrefix: string
  filters: ReturnType<typeof useOrganizationFilters>
  layout?: "grid" | "stack"
}) {
  return (
    <div className={layout === "stack" ? "grid grid-cols-1 gap-4" : "grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-3"}>
      <div className="min-w-0 space-y-2">
        <Label className={moduleLabelClass} htmlFor={`${idPrefix}-unit`}>Empresa</Label>
        <PlaceCombobox id={`${idPrefix}-unit`} icon={conceptIcon.unit} options={filters.units} selected={filters.unitIds} emptyLabel="Todas" searchPlaceholder="Pesquisar empresa" emptyResult="Nenhuma empresa encontrada." searchPath="/units" extendSearch={filters.units.length >= 100} loading={!filters.ready} onChange={filters.changeUnits} />
      </div>
      <div className="min-w-0 space-y-2">
        <Label className={moduleLabelClass} htmlFor={`${idPrefix}-team`}>Equipe</Label>
        <PlaceCombobox id={`${idPrefix}-team`} icon={conceptIcon.team} options={filters.teamOptions} selected={filters.teamIds} emptyLabel="Todas" searchPlaceholder="Pesquisar equipe" emptyResult="Nenhuma equipe encontrada." searchPath="/teams" extendSearch={filters.unitIds.length === 0 && filters.teamOptions.length >= 100} loading={!filters.ready} onChange={filters.changeTeams} />
      </div>
      <div className="min-w-0 space-y-2">
        <Label className={moduleLabelClass} htmlFor={`${idPrefix}-job`}>Função</Label>
        <PlaceCombobox id={`${idPrefix}-job`} icon={conceptIcon.job} options={filters.jobs} selected={filters.jobIds} emptyLabel="Todas" searchPlaceholder="Pesquisar função" emptyResult="Nenhuma função encontrada." searchPath="/jobs" extendSearch={filters.jobs.length >= 100} loading={!filters.ready} onChange={filters.setJobIds} />
      </div>
      <div className="min-w-0 space-y-2">
        <Label className={moduleLabelClass} htmlFor={`${idPrefix}-journey`}>Jornada</Label>
        <PlaceCombobox id={`${idPrefix}-journey`} icon={conceptIcon.journey} options={filters.journeys} selected={filters.journeyIds} emptyLabel="Todas" searchPlaceholder="Pesquisar jornada" emptyResult="Nenhuma jornada encontrada." searchPath="/journeys" extendSearch={filters.journeys.length >= 100} loading={!filters.ready} onChange={filters.setJourneyIds} />
      </div>
      <div className="min-w-0 space-y-2">
        <Label className={moduleLabelClass} htmlFor={`${idPrefix}-category`}>Categoria</Label>
        <CategoryFilterField id={`${idPrefix}-category`} categories={filters.categories} selected={filters.categoryValueIds} loading={!filters.ready} onChange={filters.setCategoryValueIds} />
      </div>
      <div className="min-w-0 space-y-2">
        <Label className={moduleLabelClass} htmlFor={`${idPrefix}-situation`}>Situação</Label>
        <SiteSelect id={`${idPrefix}-situation`} value={filters.situation} className="h-[50px]" icon={conceptIcon.situation} options={situationOptions} onChange={filters.setSituation} />
      </div>
    </div>
  )
}

export function OrganizationFiltersDrawer({
  open,
  idPrefix,
  filters,
  onClose,
}: {
  open: boolean
  idPrefix: string
  filters: ReturnType<typeof useOrganizationFilters>
  onClose: () => void
}) {
  const titleId = useId()
  const [present, setPresent] = useState(false)
  const [phase, setPhase] = useState<"in" | "out">("in")
  const closeRef = useRef(onClose)
  const phaseRef = useRef(phase)
  closeRef.current = onClose
  phaseRef.current = phase

  useEffect(() => {
    if (open) {
      setPhase("in")
      setPresent(true)
      return
    }
    if (!present) return
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
      setPresent(false)
      return
    }
    setPhase("out")
  }, [open, present])

  useEffect(() => {
    if (!present) return
    function onKey(event: KeyboardEvent) {
      if (event.key === "Escape") {
        event.preventDefault()
        closeRef.current()
      }
    }
    document.addEventListener("keydown", onKey)
    const previous = document.body.style.overflow
    document.body.style.overflow = "hidden"
    return () => {
      document.removeEventListener("keydown", onKey)
      document.body.style.overflow = previous
    }
  }, [present])

  if (!present) return null

  return createPortal(
    <div className="fixed inset-0 z-50 flex justify-end">
      <div
        className={cn("absolute inset-0 bg-[rgb(var(--ui-shadow)/0.45)]", phase === "in" ? "category-drawer-shade-in" : "category-drawer-shade-out")}
        onMouseDown={() => {
          if (phaseRef.current === "in") onClose()
        }}
      />
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby={titleId}
        className={cn(
          "relative flex h-full w-full max-w-[440px] flex-col bg-white shadow-[0_24px_64px_rgb(var(--ui-shadow)/0.18)]",
          phase === "in" ? "category-drawer-in" : "category-drawer-out",
        )}
        onAnimationEnd={(event) => {
          if (event.target !== event.currentTarget) return
          if (event.animationName === "category-drawer-out" && phaseRef.current === "out") setPresent(false)
        }}
      >
        <div className="flex items-center justify-between gap-3 border-b border-ui-line px-5 py-4">
          <h2 id={titleId} className="text-lg font-semibold text-ui-ink">
            Filtros adicionais
          </h2>
          <button
            type="button"
            className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg text-ui-slate transition-colors duration-200 hover:bg-ui-paper hover:text-ui-ink-strong focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-cta/30 motion-reduce:transition-none"
            aria-label="Fechar"
            onClick={onClose}
          >
            <X className="h-4 w-4" aria-hidden />
          </button>
        </div>
        <div className="min-h-0 flex-1 overflow-y-auto px-5 py-5">
          <OrganizationFilterFields idPrefix={idPrefix} filters={filters} layout="stack" />
        </div>
        <div className="flex items-center justify-between gap-3 border-t border-ui-line bg-white px-5 py-4">
          <button
            type="button"
            className="inline-flex h-11 items-center justify-center gap-2 rounded-[10px] border border-ui-line-strong bg-white px-4 text-sm font-semibold text-ui-ink shadow-[0_2px_6px_rgb(var(--ui-shadow)/0.06)] transition-[background-color,border-color] duration-200 hover:border-ui-line-hover hover:bg-ui-paper focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-cta/30 motion-reduce:transition-none"
            onClick={() => filters.reset()}
          >
            <RotateCcw className="h-4 w-4" strokeWidth={1.75} aria-hidden />
            Limpar
          </button>
          <button
            type="button"
            className="inline-flex h-11 min-w-[168px] items-center justify-center gap-2 rounded-[10px] bg-[rgb(var(--brand-cta))] px-5 text-sm font-semibold text-white shadow-[0_8px_20px_rgb(var(--brand-cta)/0.28)] transition-[background-color,box-shadow] duration-200 hover:bg-[rgb(var(--brand-cta-hover))] hover:shadow-[0_10px_24px_rgb(var(--brand-cta)/0.32)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-cta/30 active:translate-y-px motion-reduce:transition-none motion-reduce:active:translate-y-0"
            onClick={onClose}
          >
            <Check className="h-4 w-4" strokeWidth={1.75} aria-hidden />
            Aplicar filtros
          </button>
        </div>
      </div>
    </div>,
    document.body,
  )
}
