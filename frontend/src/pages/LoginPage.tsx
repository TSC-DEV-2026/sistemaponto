import { FormEvent, useEffect, useState } from "react"
import { Link, useLocation, useNavigate } from "react-router-dom"
import { ArrowRight, Lock, User } from "lucide-react"

import { AuthPrompt, AuthScreen, FieldBlock, authButtonClass, authInputClass } from "@/components/auth-screen"
import { ActionForm } from "@/components/ui/action-form"
import { Button } from "@/components/ui/button"
import { CpfField } from "@/components/ui/cpf-field"
import { PasswordField } from "@/components/ui/password-field"
import { login } from "@/services/auth.service"
import { useAuthStore } from "@/store/auth.store"
import { toastWarning } from "@/store/toast.store"
import { onlyDigits } from "@/utils/digits"

export function LoginPage() {
  const navigate = useNavigate()
  const location = useLocation()
  const notice = (location.state as { message?: string } | null)?.message || ""
  const [cpf, setCpf] = useState("")
  const [password, setPassword] = useState("")

  useEffect(() => {
    if (!notice) return
    toastWarning(notice)
    navigate(location.pathname, { replace: true, state: null })
  }, [notice, location.pathname, navigate])

  async function onSubmit(event: FormEvent) {
    event.preventDefault()
    try {
      const session = await login(onlyDigits(cpf), password)
      useAuthStore.getState().setSession(session)
      useAuthStore.getState().setReady(true)
      navigate(session.active_tenant ? "/" : "/select-tenant")
    } catch {
      // O interceptor já avisou o erro.
    }
  }

  return (
    <AuthScreen title="Entrar" description="Acesse sua conta para continuar.">
      <ActionForm className="mt-8" onSubmit={onSubmit}>
        <FieldBlock id="cpf" label="CPF" icon={User}>
          <CpfField
            id="cpf"
            name="username"
            autoComplete="username"
            placeholder="Digite seu CPF"
            value={cpf}
            onValueChange={setCpf}
            required
            className={authInputClass()}
          />
        </FieldBlock>

        <div className="mt-5 space-y-2">
          <FieldBlock id="password" label="Senha" icon={Lock} password>
            <PasswordField
              id="password"
              name="password"
              autoComplete="current-password"
              placeholder="Digite sua senha"
              value={password}
              onChange={(event) => setPassword(event.target.value)}
              required
              className={authInputClass(true)}
            />
          </FieldBlock>
          <Link
            to="/forgot-password"
            className="block text-right text-sm font-medium text-brand-cta transition-colors duration-150 hover:text-brand-cta-deep hover:underline focus-visible:rounded-sm focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-cta/30"
          >
            Esqueceu a senha?
          </Link>
        </div>

        <Button type="submit" className={authButtonClass}>
          Entrar
          <ArrowRight className="h-4 w-4" aria-hidden />
        </Button>
      </ActionForm>

      <AuthPrompt hint="Não tem uma conta?" action="Criar conta" to="/register" />
    </AuthScreen>
  )
}
