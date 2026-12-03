import { useEffect } from "react"

import { me } from "@/services/auth.service"
import { useAuthStore } from "@/store/auth.store"

let hydration: Promise<void> | null = null

export function hideBoot() {
  document.getElementById("boot")?.setAttribute("hidden", "")
}

function prefetchRouteChunks() {
  const path = window.location.pathname
  if (
    path === "/staff" ||
    path.startsWith("/employees") ||
    path.startsWith("/jobs") ||
    path.startsWith("/journeys") ||
    path.startsWith("/categories") ||
    path.startsWith("/units") ||
    path.startsWith("/teams") ||
    path.startsWith("/norms") ||
    path.startsWith("/holidays") ||
    path.startsWith("/reasons")
  ) {
    void import("@/pages/workforce/PeoplePage")
    void import("@/pages/workforce/EntityScreens")
  }
  if (
    path === "/structure" ||
    path === "/punch-rules" ||
    path === "/reports" ||
    path === "/notices" ||
    path === "/integrations" ||
    path === "/punches" ||
    path === "/requests" ||
    path === "/timekeeping"
  ) {
    void import("@/pages/workforce/OperationsPages")
  }
}

function hydrate(): Promise<void> {
  if (!hydration) {
    prefetchRouteChunks()
    hydration = me()
      .then((user) => {
        useAuthStore.getState().setSession(user)
      })
      .catch(() => {
        useAuthStore.getState().clear()
      })
      .finally(() => {
        useAuthStore.getState().setReady(true)
      })
  }
  return hydration
}

// Começa a sessão e o prefetch assim que o JS sobe, sem esperar o React montar.
void hydrate()

export function useSession() {
  const ready = useAuthStore((state) => state.ready)
  const isAuthenticated = useAuthStore((state) => state.isAuthenticated)
  const activeTenant = useAuthStore((state) => state.activeTenant)

  useEffect(() => {
    void hydrate()
  }, [])

  return { ready, isAuthenticated, activeTenant }
}

export function useBootSession() {
  const ready = useAuthStore((state) => state.ready)

  useEffect(() => {
    void hydrate().finally(() => {
      hideBoot()
    })
  }, [])

  useEffect(() => {
    if (ready) hideBoot()
  }, [ready])
}
