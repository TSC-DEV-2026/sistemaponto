import { FormEvent, useState } from "react"
import { ArrowRight, Mail } from "lucide-react"

import { AuthPrompt, AuthScreen, FieldBlock, authButtonClass } from "@/components/auth-screen"
import { ActionForm } from "@/components/ui/action-form"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { forgotPassword } from "@/services/auth.service"

export function ForgotPasswordPage() {
  const [email, setEmail] = useState("")

  async function onSubmit(event: FormEvent) {
    event.preventDefault()
    try {
      await forgotPassword(email.trim())
    } catch {
      // O interceptor já avisou o erro.
    }
  }

  return (
    <AuthScreen title="Esqueci a senha" description="Informe o e-mail da sua conta.">
      <ActionForm className="mt-8" onSubmit={onSubmit}>
        <FieldBlock id="email" label="E-mail" icon={Mail}>
          <Input id="email" type="email" autoComplete="email" placeholder="Digite seu e-mail" value={email} onChange={(event) => setEmail(event.target.value)} required />
        </FieldBlock>
        <Button type="submit" className={authButtonClass}>
          Enviar
          <ArrowRight className="h-4 w-4" aria-hidden />
        </Button>
      </ActionForm>
      <AuthPrompt hint="Lembrou a senha?" action="Entrar" to="/login" />
    </AuthScreen>
  )
}
