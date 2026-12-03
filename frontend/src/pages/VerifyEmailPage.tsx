import { FormEvent, useEffect, useState } from "react"
import { ArrowRight, Mail } from "lucide-react"
import { useSearchParams } from "react-router-dom"

import { AuthPrompt, AuthScreen, FieldBlock, authButtonClass } from "@/components/auth-screen"
import { ActionForm } from "@/components/ui/action-form"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { resendVerification, verifyEmail } from "@/services/auth.service"
import { toastError } from "@/store/toast.store"

export function VerifyEmailPage() {
  const [params] = useSearchParams()
  const [token] = useState(() => params.get("token") || "")
  const [email, setEmail] = useState("")
  const [confirming, setConfirming] = useState(Boolean(params.get("token")))
  const [failed, setFailed] = useState(false)

  useEffect(() => {
    if (!token) {
      return
    }
    window.history.replaceState({}, "", "/verify-email/confirm")
    verifyEmail(token)
      .then(() => setConfirming(false))
      .catch((caught: unknown) => {
        setFailed(true)
        setConfirming(false)
        toastError(caught instanceof Error ? caught.message : "Não foi possível confirmar o e-mail.")
      })
  }, [token])

  async function onSubmit(event: FormEvent) {
    event.preventDefault()
    try {
      await resendVerification(email.trim())
    } catch {
      // O interceptor já avisou o erro.
    }
  }

  return (
    <AuthScreen title="Verificar e-mail" description="Confirme o endereço para continuar.">
      {token ? (
        <div className="mt-8 space-y-4 text-center">
          {confirming && !failed ? <p className="text-sm leading-6 text-ui-body">Confirmando o link…</p> : null}
        </div>
      ) : (
        <ActionForm className="mt-8" onSubmit={onSubmit}>
          <FieldBlock id="email" label="E-mail" icon={Mail}>
            <Input id="email" type="email" autoComplete="email" placeholder="Digite seu e-mail" value={email} onChange={(event) => setEmail(event.target.value)} required />
          </FieldBlock>
          <Button type="submit" className={authButtonClass}>
            Reenviar
            <ArrowRight className="h-4 w-4" aria-hidden />
          </Button>
        </ActionForm>
      )}
      <AuthPrompt hint="Quer acessar agora?" action="Entrar" to="/login" />
    </AuthScreen>
  )
}
