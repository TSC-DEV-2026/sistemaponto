import { Trash2, X } from "lucide-react"
import { useEffect, useRef, useState, type ReactNode } from "react"
import { createPortal } from "react-dom"

import { Button } from "@/components/ui/button"
import { moduleQuietClass } from "@/components/workforce/module-visual"
import { cn } from "@/utils/cn"

export function ConfirmDeleteDialog({
  open,
  title,
  description,
  detail,
  detailLead,
  confirmLabel = "Excluir",
  pendingLabel = "Excluindo",
  onClose,
  onConfirm,
}: {
  open: boolean
  title: string
  description: string
  detail?: ReactNode
  detailLead?: ReactNode
  confirmLabel?: string
  pendingLabel?: string
  onClose: () => void
  onConfirm: () => Promise<void> | void
}) {
  const panelRef = useRef<HTMLDivElement>(null)
  const confirmRef = useRef<HTMLButtonElement>(null)
  const pendingRef = useRef(false)
  const dismissRef = useRef(() => {})
  const [pending, setPending] = useState(false)

  function dismiss() {
    if (pendingRef.current) return
    onClose()
  }

  async function confirm() {
    if (pendingRef.current) return
    pendingRef.current = true
    setPending(true)
    try {
      await onConfirm()
    } finally {
      pendingRef.current = false
      setPending(false)
    }
  }

  dismissRef.current = dismiss

  useEffect(() => {
    if (!open) return
    confirmRef.current?.focus()
  }, [open])

  useEffect(() => {
    if (!open) return
    function onKey(event: KeyboardEvent) {
      if (event.key === "Escape") {
        event.preventDefault()
        dismissRef.current()
        return
      }
      if (event.key !== "Tab" || !panelRef.current) return
      const nodes = panelRef.current.querySelectorAll<HTMLElement>("button:not([disabled])")
      if (nodes.length === 0) return
      const first = nodes[0]
      const last = nodes[nodes.length - 1]
      if (event.shiftKey && document.activeElement === first) {
        event.preventDefault()
        last.focus()
      } else if (!event.shiftKey && document.activeElement === last) {
        event.preventDefault()
        first.focus()
      }
    }
    document.addEventListener("keydown", onKey)
    const previous = document.body.style.overflow
    document.body.style.overflow = "hidden"
    return () => {
      document.removeEventListener("keydown", onKey)
      document.body.style.overflow = previous
    }
  }, [open])

  if (!open) return null

  return createPortal(
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-[rgb(var(--ui-shadow)/0.45)] p-4 sm:items-center"
      onMouseDown={(event) => {
        if (event.target === event.currentTarget) dismiss()
      }}
    >
      <div
        ref={panelRef}
        role="alertdialog"
        aria-modal="true"
        aria-labelledby="confirm-delete-title"
        aria-describedby="confirm-delete-text"
        className="w-full max-w-[480px] rounded-2xl bg-white p-6 shadow-[0_24px_64px_rgb(var(--ui-shadow)/0.18)] sm:p-7"
      >
        <h2 id="confirm-delete-title" className="text-xl font-semibold tracking-tight text-ui-ink">
          {title}
        </h2>
        <p id="confirm-delete-text" className="mt-2 text-sm leading-6 text-brand-quiet">
          {description}
        </p>
        {detail ? (
          <p className="mt-4 rounded-xl bg-ui-line-muted px-4 py-3 text-sm font-semibold text-ui-ink">
            {detail}
            {detailLead ? <span className="mt-1 block text-sm font-medium text-brand-quiet">{detailLead}</span> : null}
          </p>
        ) : null}
        <div className="mt-6 flex flex-wrap justify-end gap-2">
          <Button type="button" variant="outline" className={cn(moduleQuietClass, "h-11 px-4")} onClick={dismiss} disabled={pending}>
            <X className="h-4 w-4" aria-hidden />
            Cancelar
          </Button>
          <Button
            ref={confirmRef}
            type="button"
            variant="outline"
            className={cn(
              moduleQuietClass,
              "h-11 px-4 border-[rgb(var(--danger)/0.35)] bg-[rgb(var(--danger)/0.08)] text-danger shadow-none hover:border-[rgb(var(--danger)/0.5)] hover:bg-[rgb(var(--danger)/0.14)] hover:text-danger-ink",
            )}
            pending={pending}
            onClick={() => void confirm()}
          >
            <Trash2 className="h-4 w-4" aria-hidden />
            {pending ? pendingLabel : confirmLabel}
          </Button>
        </div>
      </div>
    </div>,
    document.body,
  )
}
