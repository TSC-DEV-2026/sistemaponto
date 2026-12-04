import { MessageCircle, Paperclip, Send, X, XCircle } from "lucide-react"
import { useEffect, useRef, useState, type FormEvent, type KeyboardEvent } from "react"
import { createPortal } from "react-dom"

import { Button } from "@/components/ui/button"
import { canOperate } from "@/navigation"
import * as support from "@/services/support.service"
import { useAuthStore } from "@/store/auth.store"
import { toastError, toastSuccess } from "@/store/toast.store"
import { apiErrorMessage } from "@/utils/api-error"

const ACCEPT = "image/png,image/jpeg,image/webp,image/gif,.zip,.rar,application/zip"
const POLL_MS = 2500

type PanelMode = "idle" | "compose" | "chat"

export function SupportChatBubble() {
  const user = useAuthStore((state) => state.user)
  const allowed = canOperate(user?.role) && Boolean(user?.active_tenant)
  const [open, setOpen] = useState(false)
  const [mode, setMode] = useState<PanelMode>("idle")
  const [session, setSession] = useState<support.SupportSession | null>(null)
  const [conversation, setConversation] = useState<support.SupportConversation | null>(null)
  const [draft, setDraft] = useState("")
  const [busy, setBusy] = useState(false)
  const [booting, setBooting] = useState(false)
  const bottomRef = useRef<HTMLDivElement>(null)
  const fileRef = useRef<HTMLInputElement>(null)
  const lastIdRef = useRef(0)
  const sessionRef = useRef<support.SupportSession | null>(null)

  useEffect(() => {
    sessionRef.current = session
  }, [session])

  async function ensureSession(): Promise<support.SupportSession> {
    if (sessionRef.current) return sessionRef.current
    const next = await support.openSession()
    sessionRef.current = next
    setSession(next)
    return next
  }

  useEffect(() => {
    if (!allowed || !open || mode !== "idle") return
    let cancelled = false
    setBooting(true)
    void (async () => {
      try {
        const current = await ensureSession()
        if (cancelled) return
        const openOnes = await support.listOpen(current)
        if (cancelled) return
        if (openOnes[0]) {
          const detail = await support.getConversation(current, openOnes[0].id)
          if (cancelled) return
          setConversation(detail)
          lastIdRef.current = detail.messages?.at(-1)?.id ?? 0
          setMode("chat")
        } else {
          setMode("compose")
        }
      } catch (error) {
        if (!cancelled) {
          toastError(apiErrorMessage(error))
          setOpen(false)
        }
      } finally {
        if (!cancelled) setBooting(false)
      }
    })()
    return () => {
      cancelled = true
    }
  }, [allowed, open, mode])

  useEffect(() => {
    if (!allowed || !open || mode !== "chat" || !session || !conversation) return
    const conversationId = conversation.id
    const timer = window.setInterval(async () => {
      try {
        const after = lastIdRef.current
        const detail = await support.getConversation(session, conversationId, after || undefined)
        setConversation((prev) => {
          if (!prev) return detail
          const incoming = detail.messages ?? []
          const merged =
            after > 0 ? [...(prev.messages ?? []), ...incoming.filter((m) => m.id > after)] : (detail.messages ?? [])
          lastIdRef.current = merged.at(-1)?.id ?? after
          return { ...prev, ...detail, messages: merged }
        })
      } catch {
        // polling silencioso
      }
    }, POLL_MS)
    return () => window.clearInterval(timer)
  }, [allowed, open, mode, session, conversation?.id])

  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: "smooth", block: "end" })
  }, [conversation?.messages?.length])

  if (!allowed || !user?.active_tenant) {
    return null
  }

  async function startChat(event?: FormEvent) {
    event?.preventDefault()
    const text = draft.trim()
    if (!text || busy) return
    setBusy(true)
    try {
      const current = await ensureSession()
      const created = await support.createConversation(current, text)
      setConversation(created)
      lastIdRef.current = created.messages?.at(-1)?.id ?? 0
      setDraft("")
      setMode("chat")
      toastSuccess("Atendimento aberto. Aguarde um atendente.")
    } catch (error) {
      toastError(apiErrorMessage(error))
    } finally {
      setBusy(false)
    }
  }

  async function send(event?: FormEvent) {
    event?.preventDefault()
    if (!session || !conversation) return
    const text = draft.trim()
    if (!text || busy) return
    setBusy(true)
    try {
      await support.sendMessage(session, conversation.id, text)
      const detail = await support.getConversation(session, conversation.id)
      setConversation(detail)
      lastIdRef.current = detail.messages?.at(-1)?.id ?? 0
      setDraft("")
    } catch (error) {
      toastError(apiErrorMessage(error))
    } finally {
      setBusy(false)
    }
  }

  async function attach(file: File | undefined) {
    if (!file || !session || !conversation || busy) return
    setBusy(true)
    try {
      await support.sendAttachment(session, conversation.id, file, draft.trim())
      const detail = await support.getConversation(session, conversation.id)
      setConversation(detail)
      lastIdRef.current = detail.messages?.at(-1)?.id ?? 0
      setDraft("")
    } catch (error) {
      toastError(apiErrorMessage(error))
    } finally {
      setBusy(false)
      if (fileRef.current) fileRef.current.value = ""
    }
  }

  async function closeChat() {
    if (!session || !conversation || busy) return
    setBusy(true)
    try {
      const updated = await support.closeConversation(session, conversation.id)
      setConversation({ ...conversation, ...updated })
      toastSuccess("Atendimento encerrado.")
    } catch (error) {
      toastError(apiErrorMessage(error))
    } finally {
      setBusy(false)
    }
  }

  function onKeyDown(event: KeyboardEvent<HTMLTextAreaElement>, action: () => void) {
    if (event.key === "Enter" && (event.ctrlKey || event.metaKey)) {
      event.preventDefault()
      action()
    }
  }

  function toggle() {
    if (open) {
      setOpen(false)
      return
    }
    setOpen(true)
    setMode("idle")
  }

  const ended = conversation?.status === "closed" || conversation?.status === "resolved"
  const company = user.active_tenant.name

  const panel = open
    ? createPortal(
        <div className="fixed bottom-20 right-4 z-[70] flex w-[min(100vw-2rem,22rem)] flex-col overflow-hidden rounded-2xl border border-ui-line bg-brand-paper shadow-xl sm:bottom-24">
          <div className="flex items-center justify-between gap-2 bg-brand-cta px-4 py-3 text-white">
            <div className="min-w-0">
              <p className="truncate text-sm font-semibold">Atendimento</p>
              <p className="truncate text-xs text-white/80">{company}</p>
            </div>
            <button type="button" className="rounded-lg p-1 hover:bg-white/15" onClick={() => setOpen(false)} aria-label="Fechar">
              <X className="h-4 w-4" />
            </button>
          </div>

          <div className="flex max-h-[min(60vh,28rem)] flex-col">
            {booting || mode === "idle" ? (
              <p className="p-6 text-center text-sm text-ui-slate">Carregando…</p>
            ) : mode === "compose" ? (
              <form className="space-y-3 p-4" onSubmit={startChat}>
                <p className="text-sm text-ui-ink">Descreva o que você precisa. A empresa já vai junto automaticamente.</p>
                <textarea
                  className="min-h-[7rem] w-full rounded-xl border border-ui-line bg-white px-3 py-2 text-sm outline-none ring-brand-cta/30 focus:ring-2"
                  placeholder="Ex.: preciso de ajuda com o fechamento do mês…"
                  value={draft}
                  maxLength={5000}
                  onChange={(event) => setDraft(event.target.value)}
                  onKeyDown={(event) => onKeyDown(event, () => void startChat())}
                />
                <Button type="submit" className="w-full" disabled={busy || !draft.trim()}>
                  <Send className="h-4 w-4" aria-hidden />
                  Iniciar atendimento
                </Button>
              </form>
            ) : (
              <>
                <div className="flex-1 space-y-2 overflow-y-auto bg-brand-mist/40 p-3">
                  {(conversation?.messages ?? []).map((message) => {
                    if (message.author_role === "system") {
                      return (
                        <p key={message.id} className="text-center text-[11px] text-ui-slate">
                          {message.body}
                        </p>
                      )
                    }
                    const mine = message.author_role === "requester"
                    const isImage = Boolean(message.attachment_content_type?.startsWith("image/") && message.attachment_url)
                    return (
                      <div key={message.id} className={`flex ${mine ? "justify-end" : "justify-start"}`}>
                        <div
                          className={`max-w-[85%] rounded-2xl px-3 py-2 text-sm ${
                            mine ? "rounded-br-sm bg-brand-cta text-white" : "rounded-bl-sm border border-ui-line bg-white"
                          }`}
                        >
                          {message.body ? <p className="whitespace-pre-wrap break-words">{message.body}</p> : null}
                          {message.attachment_url ? (
                            <div className="mt-1">
                              {isImage ? (
                                <a href={message.attachment_url} target="_blank" rel="noreferrer">
                                  <img
                                    src={message.attachment_url}
                                    alt={message.attachment_name || "anexo"}
                                    className="max-h-36 rounded-lg"
                                  />
                                </a>
                              ) : (
                                <a
                                  href={message.attachment_url}
                                  target="_blank"
                                  rel="noreferrer"
                                  className={`inline-flex items-center gap-1 underline ${mine ? "text-white" : "text-brand-cta"}`}
                                >
                                  <Paperclip className="h-3.5 w-3.5" />
                                  {message.attachment_name || "Anexo"}
                                </a>
                              )}
                            </div>
                          ) : null}
                        </div>
                      </div>
                    )
                  })}
                  <div ref={bottomRef} />
                </div>
                {ended ? (
                  <div className="space-y-2 border-t border-ui-line p-3">
                    <p className="text-center text-xs text-ui-slate">
                      {conversation?.status === "closed" ? "Atendimento encerrado." : "Atendimento resolvido."}
                    </p>
                    <Button
                      type="button"
                      variant="outline"
                      className="w-full"
                      onClick={() => {
                        setConversation(null)
                        setMode("compose")
                        setDraft("")
                      }}
                    >
                      Novo atendimento
                    </Button>
                  </div>
                ) : (
                  <form className="flex items-end gap-2 border-t border-ui-line p-3" onSubmit={send}>
                    <input
                      ref={fileRef}
                      type="file"
                      className="hidden"
                      accept={ACCEPT}
                      onChange={(event) => void attach(event.target.files?.[0])}
                    />
                    <button
                      type="button"
                      className="rounded-xl border border-ui-line p-2 text-ui-ink hover:bg-brand-mist"
                      onClick={() => fileRef.current?.click()}
                      aria-label="Anexar"
                      disabled={busy}
                    >
                      <Paperclip className="h-4 w-4" />
                    </button>
                    <textarea
                      rows={2}
                      className="min-h-[2.5rem] flex-1 resize-none rounded-xl border border-ui-line bg-white px-3 py-2 text-sm outline-none ring-brand-cta/30 focus:ring-2"
                      placeholder="Mensagem…"
                      value={draft}
                      maxLength={5000}
                      onChange={(event) => setDraft(event.target.value)}
                      onKeyDown={(event) => onKeyDown(event, () => void send())}
                    />
                    <button
                      type="submit"
                      className="rounded-xl bg-brand-cta p-2 text-white disabled:opacity-50"
                      disabled={busy || !draft.trim()}
                      aria-label="Enviar"
                    >
                      <Send className="h-4 w-4" />
                    </button>
                    <button
                      type="button"
                      className="rounded-xl border border-ui-line p-2 text-ui-ink hover:bg-brand-mist"
                      onClick={() => void closeChat()}
                      disabled={busy}
                      aria-label="Encerrar"
                      title="Encerrar"
                    >
                      <XCircle className="h-4 w-4" />
                    </button>
                  </form>
                )}
              </>
            )}
          </div>
        </div>,
        document.body,
      )
    : null

  return (
    <>
      <button
        type="button"
        onClick={toggle}
        className="fixed bottom-4 right-4 z-[70] flex h-14 w-14 items-center justify-center rounded-full bg-brand-cta text-white shadow-lg transition hover:brightness-110 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand-cta"
        aria-label={open ? "Fechar atendimento" : "Abrir atendimento"}
      >
        {open ? <X className="h-6 w-6" /> : <MessageCircle className="h-6 w-6" />}
      </button>
      {panel}
    </>
  )
}
