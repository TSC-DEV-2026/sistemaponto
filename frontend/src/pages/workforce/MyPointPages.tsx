import { useEffect, useState } from "react"

import { OwnClockSummary } from "@/components/workforce/OwnClockSummary"
import { Spinner } from "@/components/ui/spinner"
import { moduleCardClass } from "@/components/workforce/module-visual"
import { listRecords, type Employee } from "@/services/workforce.service"
import { useAuthStore } from "@/store/auth.store"
import { conceptIcon } from "@/utils/concept-icons"

function OwnEmployeePanel({ panel }: { panel: "punches" | "bank" }) {
  const personId = useAuthStore((state) => state.user?.person_id)
  const tenantId = useAuthStore((state) => state.activeTenant?.id)
  const [employee, setEmployee] = useState<Employee | null>(null)
  const [loading, setLoading] = useState(true)
  const Icon = panel === "bank" ? conceptIcon.hourBank : conceptIcon.point
  const title = panel === "bank" ? "Banco de horas" : "Minhas marcações"
  const lead = panel === "bank" ? "Consulte o saldo do seu banco." : "Consulte o histórico das suas marcações."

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

  return (
    <div className="w-full min-w-0 space-y-4">
      <section className={moduleCardClass}>
        <div className="flex items-center gap-3">
          <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-[rgb(var(--tone-blue)/0.12)] text-tone-blue" aria-hidden>
            <Icon className="h-5 w-5" strokeWidth={1.75} />
          </span>
          <div className="min-w-0">
            <h2 className="text-lg font-semibold text-ui-ink">{title}</h2>
            <p className="text-sm text-ui-slate">{lead}</p>
          </div>
        </div>
      </section>
      {loading ? (
        <div className="flex justify-center rounded-[14px] border border-ui-line bg-white px-5 py-10">
          <Spinner label="Carregando as suas informações" />
        </div>
      ) : null}
      {!loading && !employee ? (
        <section className="rounded-[14px] border border-ui-line bg-white px-5 py-10 text-center shadow-[0_8px_24px_rgb(var(--ui-shadow)/0.04)]">
          <p className="text-[15px] font-semibold text-ui-ink">Cadastro não vinculado</p>
          <p className="mt-1 text-sm text-brand-quiet">O cadastro precisa estar ligado ao acesso para mostrar o seu ponto.</p>
        </section>
      ) : null}
      {!loading && employee ? (
        <OwnClockSummary
          employeeId={employee.id}
          hourBank={employee.hour_bank}
          panel={panel}
        />
      ) : null}
    </div>
  )
}

export function MyPunchesPage() {
  return <OwnEmployeePanel panel="punches" />
}

export function MyHourBankPage() {
  return <OwnEmployeePanel panel="bank" />
}
