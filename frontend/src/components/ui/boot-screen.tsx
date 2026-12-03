import { Spinner } from "@/components/ui/spinner"
import { cn } from "@/utils/cn"

export function BootScreen({ label = "Carregando", embedded = false }: { label?: string; embedded?: boolean }) {
  return (
    <div
      className={cn(
        "flex w-full items-center justify-center px-6",
        embedded ? "min-h-[40vh] py-10" : "min-h-dvh bg-[hsl(var(--background))]",
      )}
    >
      <div className="flex flex-col items-center gap-3">
        <Spinner label={label} className="h-8 w-8 text-brand-cta" />
        <p className="text-sm font-medium text-ui-slate">{label}…</p>
      </div>
    </div>
  )
}
