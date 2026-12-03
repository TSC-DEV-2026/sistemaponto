import { Bell, Layers, ChevronRight, IdCard, KeyRound, Mail, Pencil, Save, Send, Shield, User, X, type LucideIcon } from "lucide-react"
import { FormEvent, useEffect, useState, type CSSProperties, type ReactNode } from "react"
import { Link } from "react-router-dom"

import { ActionForm } from "@/components/ui/action-form"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { Spinner } from "@/components/ui/spinner"
import { moduleCardClass, moduleFieldClass, moduleLabelClass, modulePrimaryClass, moduleQuietClass } from "@/components/workforce/module-visual"
import { me, resendVerification, updateAccount } from "@/services/auth.service"
import { useAuthStore } from "@/store/auth.store"
import { toastError } from "@/store/toast.store"
import { cn } from "@/utils/cn"
import { formatCpf } from "@/utils/digits"

const cardShadow = "shadow-[0_4px_12px_rgb(var(--ui-shadow)/0.035),0_10px_28px_rgb(var(--ui-shadow)/0.045)]"

function shown(value: string | undefined) {
  const text = (value || "").trim()
  return text ? text : <span className="font-medium text-ui-slate-soft">Não informado</span>
}

function initials(name: string) {
  const parts = name.trim().split(/\s+/).filter(Boolean)
  if (parts.length === 0) return "?"
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase()
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase()
}

function IconTile({ icon: Icon }: { icon: LucideIcon }) {
  return (
    <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-[rgb(var(--tone-blue)/0.12)] text-tone-blue" aria-hidden>
      <Icon className="h-5 w-5" strokeWidth={1.75} />
    </span>
  )
}

function AccountFact({ icon: Icon, label, value, wrap = false }: { icon: LucideIcon; label: string; value: ReactNode; wrap?: boolean }) {
  return (
    <div className="flex min-h-[66px] min-w-0 items-center gap-3 rounded-[12px] border border-ui-line-hair bg-ui-canvas px-3.5 py-3">
      <span className="flex h-[38px] w-[38px] shrink-0 items-center justify-center rounded-[10px] bg-[rgb(var(--tone-blue)/0.12)] text-tone-blue" aria-hidden>
        <Icon className="h-[18px] w-[18px]" strokeWidth={1.75} />
      </span>
      <div className="min-w-0">
        <p className="text-xs leading-4 text-ui-slate">{label}</p>
        <p className={cn("mt-0.5 text-[15px] font-semibold leading-5 text-ui-ink", wrap ? "break-all" : "truncate")}>{value}</p>
      </div>
    </div>
  )
}

function SettingsLink({
  to,
  icon: Icon,
  title,
  text,
}: {
  to: string
  icon: LucideIcon
  title: string
  text?: string
}) {
  return (
    <Link
      to={to}
      className={cn(
        "dashboard-card group flex items-center gap-4 rounded-[16px] border border-ui-line bg-white px-5 py-5",
        cardShadow,
      )}
      style={
        {
          "--card-hover-shadow": "0 12px 24px rgb(var(--info-ink)/0.12), 0 20px 40px rgb(var(--info-ink)/0.07)",
          "--card-hover-border": "rgb(var(--tone-blue)/0.22)",
          "--card-arrow-hover": "rgb(var(--tone-blue-soft))",
        } as CSSProperties
      }
    >
      <span className="flex h-12 w-12 shrink-0 items-center justify-center rounded-[12px] bg-[rgb(var(--tone-blue)/0.12)] text-tone-blue" aria-hidden>
        <Icon className="h-5 w-5" strokeWidth={1.75} />
      </span>
      <span className="min-w-0 flex-1">
        <span className="block truncate text-[15px] font-semibold text-ui-ink">{title}</span>
        {text ? <span className="mt-0.5 block text-sm text-ui-slate">{text}</span> : null}
      </span>
      <span className="card-arrow-wrap flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-ui-line-muted text-ui-slate" aria-hidden>
        <ChevronRight className="card-arrow h-4 w-4" strokeWidth={1.75} />
      </span>
    </Link>
  )
}

const management = [
  { icon: Layers, title: "Organizações", text: "Gerenciar organizações.", to: "/tenants", admin: false },
  { icon: Bell, title: "Notificações", text: "Configurações de notificações.", to: "/notices?tab=notices", admin: false },
  { icon: Shield, title: "Permissões e acessos", text: "Gerenciar acessos.", to: "/memberships", admin: true },
] as const

export function SettingsPage() {
  const user = useAuthStore((state) => state.user)
  const setSession = useAuthStore((state) => state.setSession)
  const [editing, setEditing] = useState(false)
  const [name, setName] = useState(user?.full_name || "")
  const [email, setEmail] = useState(user?.email || "")
  const [resendEmail, setResendEmail] = useState(user?.email || "")
  const [loaded, setLoaded] = useState(Boolean(user))

  useEffect(() => {
    let active = true
    me()
      .then((next) => {
        if (!active) return
        setSession(next)
        setName(next.full_name)
        setEmail(next.email)
        setResendEmail(next.email)
        setLoaded(true)
      })
      .catch((caught: unknown) => {
        if (active) {
          setLoaded(true)
          toastError(caught instanceof Error ? caught.message : "Não foi possível carregar a conta.")
        }
      })
    return () => {
      active = false
    }
  }, [setSession])

  async function onSave(event: FormEvent) {
    event.preventDefault()
    try {
      const saved = await updateAccount(name.trim(), email.trim())
      setSession(saved)
      setName(saved.full_name)
      setEmail(saved.email)
      setResendEmail(saved.email)
      setEditing(false)
    } catch {
      // O interceptor já avisou o erro.
    }
  }

  async function onResend(event: FormEvent) {
    event.preventDefault()
    try {
      await resendVerification(resendEmail.trim())
    } catch {
      // O interceptor já avisou o erro.
    }
  }

  const verified = Boolean(user?.email_verified)
  const displayName = user?.full_name || ""
  const accountAdmin = user?.role === "admin"
  const links = accountAdmin ? management : management.filter((item) => item.title === "Notificações")

  return (
    <div className="w-full min-w-0 space-y-4">
      {accountAdmin ? (
        <section className={cn(moduleCardClass, "space-y-5")}>
          <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
            <div className="flex min-w-0 items-center gap-3">
              <span className="flex h-12 w-12 shrink-0 items-center justify-center rounded-full bg-[rgb(var(--tone-blue)/0.12)] text-sm font-semibold text-tone-blue" aria-hidden>
                {initials(displayName)}
              </span>
              <div className="min-w-0">
                <h2 className="truncate text-lg font-semibold text-ui-ink">{displayName.trim() || "Minha conta"}</h2>
                <p className="text-sm text-ui-slate">Informações do perfil</p>
              </div>
            </div>
            {loaded && user && !editing ? (
              <Button
                type="button"
                className={cn(moduleQuietClass, "h-11 w-full px-4 sm:w-auto")}
                onClick={() => {
                  setName(user.full_name || "")
                  setEmail(user.email || "")
                  setEditing(true)
                }}
              >
                <Pencil className="h-4 w-4 text-brand-cta" />
                Editar
              </Button>
            ) : null}
          </div>
          {!loaded ? (
            <div className="flex justify-center py-10" role="status">
              <Spinner label="Carregando a conta" className="h-8 w-8 text-brand-cta" />
            </div>
          ) : null}
          {loaded && user && editing ? (
            <ActionForm className="space-y-4" onSubmit={onSave}>
              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <div className="space-y-2">
                  <Label className={moduleLabelClass} htmlFor="account-name">Nome</Label>
                  <Input id="account-name" className={moduleFieldClass} value={name} onChange={(event) => setName(event.target.value)} required />
                </div>
                <div className="space-y-2">
                  <Label className={moduleLabelClass} htmlFor="account-email">E-mail</Label>
                  <Input id="account-email" className={moduleFieldClass} type="email" value={email} onChange={(event) => setEmail(event.target.value)} required />
                </div>
              </div>
              <AccountFact icon={IdCard} label="CPF" value={shown(formatCpf(user.cpf || ""))} />
              <div className="flex flex-wrap justify-end gap-2">
                <Button
                  type="button"
                  className={cn(moduleQuietClass, "h-11 px-4")}
                  onClick={() => {
                    setName(user.full_name || "")
                    setEmail(user.email || "")
                    setEditing(false)
                  }}
                >
                  <X className="h-4 w-4" />
                  Cancelar
                </Button>
                <Button type="submit" className={modulePrimaryClass}>
                  <Save className="h-4 w-4" />
                  Salvar
                </Button>
              </div>
            </ActionForm>
          ) : null}
          {loaded && user && !editing ? (
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-3">
              <AccountFact icon={User} label="Nome" value={shown(user.full_name)} />
              <AccountFact icon={Mail} label="E-mail" value={shown(user.email)} wrap />
              <AccountFact icon={IdCard} label="CPF" value={shown(formatCpf(user.cpf || ""))} />
            </div>
          ) : null}
        </section>
      ) : null}

      <section className={cn(moduleCardClass, "space-y-4")}>
        <div className="flex items-center gap-3">
          <IconTile icon={KeyRound} />
          <div className="min-w-0">
            <h2 className="text-lg font-semibold text-ui-ink">Segurança</h2>
            <p className="text-sm text-ui-slate">Gerencie a senha de acesso à sua conta.</p>
          </div>
        </div>
        <SettingsLink to="/change-password" icon={KeyRound} title="Trocar senha" />
      </section>

      {accountAdmin ? (
        <section className={cn(moduleCardClass, "space-y-4")}>
          <div className="flex items-center gap-3">
            <IconTile icon={Mail} />
            <div className="min-w-0 flex-1">
              <div className="flex flex-wrap items-center gap-3">
                <h2 className="text-lg font-semibold text-ui-ink">Verificação de e-mail</h2>
                {loaded && user ? (
                  <span className={cn("shrink-0 rounded-full px-2.5 py-1 text-xs font-semibold", verified ? "bg-brand-tint text-brand-cta" : "bg-ui-paper text-ui-slate")}>
                    {verified ? "Confirmado" : "Não confirmado"}
                  </span>
                ) : null}
              </div>
              {loaded && user && !verified ? <p className="text-sm text-ui-slate">O acesso não depende dessa confirmação.</p> : null}
            </div>
          </div>
          {!loaded ? (
            <div className="flex justify-center py-8" role="status">
              <Spinner label="Carregando a verificação" className="h-8 w-8 text-brand-cta" />
            </div>
          ) : user ? (
            <ActionForm className="space-y-3" onSubmit={onResend}>
              <div className="space-y-2">
                <Label className={moduleLabelClass} htmlFor="email">E-mail</Label>
                <Input id="email" className={cn(moduleFieldClass, "h-[46px]")} type="email" value={resendEmail} onChange={(event) => setResendEmail(event.target.value)} required />
              </div>
              <div className="flex justify-end">
                <Button type="submit" className={cn(moduleQuietClass, "h-11 px-4")}>
                  <Send className="h-4 w-4" />
                  Reenviar
                </Button>
              </div>
            </ActionForm>
          ) : null}
        </section>
      ) : null}

      <section className={cn(moduleCardClass, "space-y-4")}>
        <div className="flex items-center gap-3">
          <IconTile icon={Layers} />
          <div className="min-w-0">
            <h2 className="text-lg font-semibold text-ui-ink">Gerenciamento do sistema</h2>
            <p className="text-sm text-ui-slate">Atalhos para as configurações gerais.</p>
          </div>
        </div>
        <div className={cn("grid gap-3", links.length > 1 ? "grid-cols-1 sm:grid-cols-2" : "grid-cols-1")}>
          {links.map((item) => (
            <SettingsLink key={item.to} to={item.to} icon={item.icon} title={item.title} text={item.text} />
          ))}
        </div>
      </section>
    </div>
  )
}
