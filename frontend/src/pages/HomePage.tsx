import { useEffect, useState, type CSSProperties, type ReactNode } from "react"
import { Link } from "react-router-dom"
import { Check, ChevronRight, Clock, Smartphone, type LucideIcon } from "lucide-react"

import { OwnClockSummary } from "@/components/workforce/OwnClockSummary"
import { getDashboard, listRecords, type Dashboard, type Employee, type Subscription } from "@/services/workforce.service"
import { useAuthStore } from "@/store/auth.store"
import { toastError } from "@/store/toast.store"
import { cn } from "@/utils/cn"
import { conceptIcon } from "@/utils/concept-icons"
import { showMoney, subscriptionStatusLabel } from "@/utils/labels"
import { formatDate, trialDaysLeft, trialEnded } from "@/utils/trial"

const cardShadow = "shadow-[0_4px_12px_rgb(var(--ui-shadow)/0.035),0_10px_28px_rgb(var(--ui-shadow)/0.045)]"

const greenLift = {
  hoverShadow: "0 12px 24px rgb(var(--brand-cta)/0.12), 0 20px 40px rgb(var(--brand-cta)/0.07)",
  hoverBorder: "rgb(var(--brand-cta)/0.22)",
  arrowHover: "rgb(var(--brand-wash))",
}

type Tone = {
  card: string
  iconWrap: string
  icon: string
  action: string
  hoverShadow: string
  hoverBorder: string
  arrowHover: string
}

const tones = {
  green: {
    card: "bg-white",
    iconWrap: "bg-brand-wash",
    icon: "text-brand-cta",
    action: "bg-brand-soft text-brand-cta",
    ...greenLift,
  },
  blue: {
    card: "bg-white",
    iconWrap: "bg-tone-blue-soft",
    icon: "text-tone-blue",
    action: "bg-tone-blue-wash text-tone-blue",
    hoverShadow: "0 12px 24px rgb(var(--info-ink)/0.12), 0 20px 40px rgb(var(--info-ink)/0.07)",
    hoverBorder: "rgb(var(--info-ink)/0.22)",
    arrowHover: "rgb(var(--tone-blue-arrow))",
  },
  gold: {
    card: "bg-tone-gold-card",
    iconWrap: "bg-tone-gold-soft",
    icon: "text-tone-gold",
    action: "bg-tone-gold-wash text-tone-gold",
    hoverShadow: "0 12px 24px rgb(var(--tone-gold-glow)/0.12), 0 20px 40px rgb(var(--tone-gold-glow)/0.07)",
    hoverBorder: "rgb(var(--tone-gold-glow)/0.22)",
    arrowHover: "rgb(var(--tone-gold-arrow))",
  },
  lilac: {
    card: "bg-tone-lilac-card",
    iconWrap: "bg-tone-lilac-soft",
    icon: "text-tone-lilac",
    action: "bg-tone-lilac-wash text-tone-lilac",
    hoverShadow: "0 12px 24px rgb(var(--tone-lilac-glow)/0.12), 0 20px 40px rgb(var(--tone-lilac-glow)/0.07)",
    hoverBorder: "rgb(var(--tone-lilac-glow)/0.22)",
    arrowHover: "rgb(var(--tone-lilac-arrow))",
  },
  plan: {
    card: "bg-brand-soft",
    iconWrap: "bg-brand-wash",
    icon: "text-brand-cta",
    action: "bg-brand-soft text-brand-cta",
    ...greenLift,
  },
} satisfies Record<string, Tone>

function LoadingLine() {
  return (
    <p className="mt-1" aria-hidden={false}>
      <span className="sr-only">Carregando</span>
      <span className="block h-4 w-48 max-w-full animate-pulse rounded bg-ui-pulse" />
    </p>
  )
}

function MetricLine({ state, children }: { state: string; children: ReactNode }) {
  if (state === "error") {
    return null
  }
  if (state !== "ready") {
    return <LoadingLine />
  }
  return <p className="mt-1 text-sm leading-relaxed text-brand-muted">{children}</p>
}

function BoardCard({
  tone,
  icon: Icon,
  title,
  href,
  children,
}: {
  tone: Tone
  icon: LucideIcon
  title: string
  href: string
  children: ReactNode
}) {
  return (
    <Link
      to={href}
      className={cn(
        "dashboard-card flex cursor-pointer items-center gap-4 rounded-[14px] border border-ui-line-hair px-5 py-5",
        cardShadow,
        tone.card,
      )}
      style={
        {
          "--card-hover-shadow": tone.hoverShadow,
          "--card-hover-border": tone.hoverBorder,
          "--card-arrow-hover": tone.arrowHover,
        } as CSSProperties
      }
    >
      <div className={cn("flex h-[52px] w-[52px] shrink-0 items-center justify-center rounded-xl", tone.iconWrap)}>
        <Icon className={cn("h-[22px] w-[22px]", tone.icon)} strokeWidth={1.75} aria-hidden />
      </div>
      <div className="min-w-0 flex-1">
        <h2 className="text-base font-semibold text-brand-ink">{title}</h2>
        {children}
      </div>
      <span className={cn("card-arrow-wrap flex h-9 w-9 shrink-0 items-center justify-center rounded-full", tone.action)} aria-hidden>
        <ChevronRight className="card-arrow h-4 w-4" strokeWidth={1.75} />
      </span>
    </Link>
  )
}

function firstNameOf(fullName: string | null | undefined) {
  const first = (fullName || "").trim().split(/\s+/).filter(Boolean)[0]
  return first || "olá"
}

function WelcomeBanner({ name }: { name: string }) {
  return (
    <section className="relative overflow-hidden rounded-[22px] border border-[rgb(var(--tone-blue)/0.12)] bg-[linear-gradient(135deg,rgb(var(--info-wash))_0%,rgb(var(--tone-blue-soft))_48%,rgb(231_238_248)_100%)] px-6 py-7 shadow-[0_10px_28px_rgb(var(--info-ink)/0.06)] sm:px-8 sm:py-8">
      <div className="pointer-events-none absolute -right-10 -top-16 h-56 w-56 rounded-full bg-[radial-gradient(circle,rgb(var(--tone-blue)/0.16)_0%,rgb(var(--tone-blue)/0)_70%)]" aria-hidden />
      <div className="pointer-events-none absolute -bottom-20 right-24 h-48 w-48 rounded-full bg-[radial-gradient(circle,rgb(var(--tone-blue)/0.12)_0%,rgb(var(--tone-blue)/0)_72%)]" aria-hidden />
      <div className="relative z-10 flex flex-col gap-6 lg:flex-row lg:items-center lg:justify-between">
        <div className="min-w-0 max-w-xl">
          <h2 className="text-[2rem] font-bold tracking-tight text-ui-ink sm:text-[2.35rem]">Olá, {name}!</h2>
          <div className="mt-4 inline-flex max-w-full items-center gap-3 rounded-2xl bg-[#d4e6fb] px-4 py-3.5 sm:px-5">
            <Smartphone className="h-5 w-5 shrink-0 text-[#24549e]" strokeWidth={1.85} aria-hidden />
            <p className="min-w-0 text-[15px] font-semibold leading-5 text-[#15233f]">
              Para uma melhor visualização, acesse pelo celular.
            </p>
          </div>
        </div>
        <div className="relative mx-auto flex h-[168px] w-[170px] shrink-0 items-center justify-center lg:mx-0" aria-hidden>
          <div className="relative flex h-[148px] w-[86px] flex-col items-center rounded-[22px] border-[3px] border-[rgb(var(--tone-blue)/0.55)] bg-white shadow-[0_14px_30px_rgb(var(--info-ink)/0.14)]">
            <span className="mt-2 h-1.5 w-10 rounded-full bg-[rgb(var(--tone-blue)/0.2)]" />
            <span className="mt-5 flex h-12 w-12 items-center justify-center rounded-2xl bg-[rgb(var(--tone-blue)/0.12)] text-tone-blue">
              <Clock className="h-6 w-6" strokeWidth={1.75} />
            </span>
            <span className="mt-4 flex h-8 w-8 items-center justify-center rounded-full bg-tone-blue text-white shadow-[0_6px_14px_rgb(var(--tone-blue)/0.28)]">
              <Check className="h-4 w-4" strokeWidth={2.5} />
            </span>
          </div>
        </div>
      </div>
    </section>
  )
}

function ShortcutCard({
  icon: Icon,
  title,
  href,
}: {
  icon: LucideIcon
  title: string
  href: string
}) {
  return (
    <Link
      to={href}
      className={cn(
        "dashboard-card group flex items-center gap-4 rounded-[16px] border border-ui-line bg-white px-5 py-5",
        cardShadow,
      )}
      style={
        {
          "--card-hover-shadow": greenLift.hoverShadow,
          "--card-hover-border": "rgb(var(--tone-blue)/0.22)",
          "--card-arrow-hover": "rgb(var(--tone-blue-soft))",
        } as CSSProperties
      }
    >
      <span className="flex h-12 w-12 shrink-0 items-center justify-center rounded-[12px] bg-[rgb(var(--tone-blue)/0.12)] text-tone-blue" aria-hidden>
        <Icon className="h-5 w-5" strokeWidth={1.75} />
      </span>
      <span className="min-w-0 flex-1 truncate text-[15px] font-semibold text-ui-ink">{title}</span>
      <span className="card-arrow-wrap flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-ui-line-muted text-ui-slate" aria-hidden>
        <ChevronRight className="card-arrow h-4 w-4" strokeWidth={1.75} />
      </span>
    </Link>
  )
}

function OwnAccountFoot({ showBank, quietWhenUnlinked = false }: { showBank: boolean; quietWhenUnlinked?: boolean }) {
  const personId = useAuthStore((state) => state.user?.person_id)
  const tenantId = useAuthStore((state) => state.activeTenant?.id)
  const [employee, setEmployee] = useState<Employee | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    let active = true
    setLoading(true)
    const load = personId
      ? listRecords<Employee>("/employees", { page: 1, limit: 1, person_id: personId })
      : Promise.resolve(null)
    load
      .then((page) => {
        if (active) setEmployee(page?.items[0] ?? null)
      })
      .catch(() => {
        if (active) setEmployee(null)
      })
      .finally(() => {
        if (active) setLoading(false)
      })
    return () => {
      active = false
    }
  }, [personId, tenantId])

  if (loading) return quietWhenUnlinked ? null : <p className="text-sm text-brand-quiet">Carregando as suas informações.</p>
  if (!employee) return quietWhenUnlinked ? null : <p className="text-sm text-brand-quiet">O cadastro precisa estar ligado ao acesso para mostrar o seu ponto.</p>
  return <OwnClockSummary employeeId={employee.id} hourBank={employee.hour_bank} showBank={showBank} />
}

function MemberHome() {
  const fullName = useAuthStore((state) => state.user?.full_name)
  return (
    <div className="space-y-5">
      <WelcomeBanner name={firstNameOf(fullName)} />
      <div className="grid grid-cols-1 gap-4 md:grid-cols-3">
        <ShortcutCard icon={conceptIcon.point} title="Minhas marcações" href="/my-punches" />
        <ShortcutCard icon={conceptIcon.hourBank} title="Banco de horas" href="/my-hour-bank" />
        <ShortcutCard icon={conceptIcon.request} title="Solicitações" href="/requests" />
      </div>
    </div>
  )
}

export function HomePage() {
  const user = useAuthStore((state) => state.user)
  const tenant = useAuthStore((state) => state.activeTenant)
  const isAdmin = user?.role === "admin"
  const member = user?.role === "member"
  const ended = tenant ? trialEnded(tenant.trial_ends_at) : false
  const days = tenant ? trialDaysLeft(tenant.trial_ends_at) : 0
  const [board, setBoard] = useState<Dashboard | null>(null)
  const [boardState, setBoardState] = useState("loading")
  const [plan, setPlan] = useState<Subscription | null>(null)

  useEffect(() => {
    if (member) return
    let active = true
    setBoardState("loading")
    getDashboard()
      .then((data) => {
        if (active) {
          setBoard(data)
          setBoardState("ready")
        }
      })
      .catch((caught: unknown) => {
        if (active) {
          setBoard(null)
          setBoardState("error")
          toastError(caught instanceof Error ? caught.message : "Não foi possível carregar.")
        }
      })
    return () => {
      active = false
    }
  }, [member, tenant?.id])

  useEffect(() => {
    if (!isAdmin) {
      setPlan(null)
      return
    }
    let active = true
    listRecords<Subscription>("/subscriptions", { page: 1, limit: 1 })
      .then((page) => {
        if (active) {
          setPlan(page.items[0] ?? null)
        }
      })
      .catch(() => {
        if (active) {
          setPlan(null)
        }
      })
    return () => {
      active = false
    }
  }, [isAdmin, tenant?.id])

  const pending = board
    ? board.pending_adjustments + board.pending_allowances + board.pending_certificates + board.pending_leaves + board.pending_vacations
    : 0

  const people = board ? `Funcionários ativos ${board.active_employees}. ` : ""
  const planText = plan
    ? `${subscriptionStatusLabel[plan.status] || plan.status}. Capacidade ${plan.capacity}. Mensalidade ${showMoney(plan.monthly_amount_cents)}. ${showMoney(plan.price_cents)} por pessoa. ${people}Termina em ${formatDate(plan.period_end)}.`
    : tenant
      ? `${ended ? "Trial encerrado. Contrate um plano." : `Trial. ${days} dia(s) restante(s).`} Capacidade ${tenant.employee_capacity}. ${people}Termina em ${formatDate(tenant.trial_ends_at)}.`
      : ""

  if (member) {
    return (
      <div className="-mx-4 -my-6 bg-brand-paper px-6 py-7 md:-mx-8 md:px-8 md:py-8">
        <div className="mx-auto max-w-[1240px]">
          <MemberHome />
        </div>
      </div>
    )
  }

  return (
    <div className="-mx-4 -my-6 bg-brand-paper px-6 py-7 md:-mx-8 md:px-8 md:py-8">
      <div className="mx-auto max-w-[1240px]">
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          <BoardCard tone={tones.green} icon={conceptIcon.employee} title="Hoje" href="/staff?tab=employees">
            <MetricLine state={boardState}>
              {board ? `${board.active_employees} funcionários ativos.` : null}
            </MetricLine>
          </BoardCard>
          <BoardCard tone={tones.blue} icon={conceptIcon.point} title="Ponto" href="/timekeeping?tab=calculations">
            <MetricLine state={boardState}>
              {board ? `${board.punches_today} marcações hoje. A apuração do período fica em Ponto.` : null}
            </MetricLine>
          </BoardCard>
          <BoardCard
            tone={tones.gold}
            icon={conceptIcon.request}
            title="Solicitações"
            href="/requests"
          >
            <MetricLine state={boardState}>
              {board
                ? `${pending} pendentes. ${board.pending_adjustments} correções, ${board.pending_allowances} abonos, ${board.pending_certificates} atestados, ${board.pending_leaves} afastamentos, ${board.pending_vacations} férias.`
                : null}
            </MetricLine>
          </BoardCard>
          <BoardCard
            tone={tones.lilac}
            icon={conceptIcon.closing}
            title="Fechamento"
            href="/timekeeping?tab=closings"
          >
            <MetricLine state={boardState}>
              {board ? `${board.open_closings} período(s) em conferência.` : null}
            </MetricLine>
          </BoardCard>
          {isAdmin ? (
            <div className="md:col-span-2">
              <BoardCard tone={tones.plan} icon={conceptIcon.plan} title="Plano" href="/plan?tab=subscriptions">
                {planText ? <p className="mt-1 text-sm leading-relaxed text-brand-muted">{planText}</p> : <LoadingLine />}
              </BoardCard>
            </div>
          ) : null}
        </div>
        <div className="mt-4">
          <OwnAccountFoot showBank quietWhenUnlinked={isAdmin} />
        </div>
      </div>
    </div>
  )
}
