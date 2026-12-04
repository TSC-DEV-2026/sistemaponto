import axios, { type AxiosInstance } from "axios"

import { api } from "@/services/api"
import type { ApiResponse } from "@/types/api"

export type SupportSession = {
  access_token: string
  token_type: string
  expires_at: string
  api_base: string
}

export type SupportMessage = {
  id: number
  conversation_id: number
  author_person_id: number
  author_name: string | null
  author_role: string
  body: string
  attachment_name: string | null
  attachment_content_type: string | null
  attachment_url: string | null
  created_at: string
}

export type SupportConversation = {
  id: number
  requester_person_id: number
  requester_name: string | null
  company_label: string | null
  status: "open" | "resolved" | "closed"
  assignee_person_id: number | null
  assignee_name: string | null
  last_message_preview: string | null
  created_at: string
  updated_at: string
  last_message_at: string
  messages?: SupportMessage[]
}

function request<T>(promise: Promise<{ data: ApiResponse<T> }>): Promise<T> {
  return promise.then((response) => {
    if (response.data.error || response.data.data === null || response.data.data === undefined) {
      throw new Error(response.data.error?.message || "Erro no atendimento")
    }
    return response.data.data
  })
}

export function openSession(): Promise<SupportSession> {
  return request(api.post<ApiResponse<SupportSession>>("/support/session"))
}

function helperClient(session: SupportSession): AxiosInstance {
  const client = axios.create({
    baseURL: session.api_base,
    headers: {
      Authorization: `Bearer ${session.access_token}`,
      "X-Client": "web",
    },
  })
  return client
}

export async function listOpen(session: SupportSession): Promise<SupportConversation[]> {
  const client = helperClient(session)
  const response = await client.get<ApiResponse<{ items: SupportConversation[] }>>("/widget/conversations", {
    params: { status: "open", page: 1, limit: 20 },
  })
  return response.data.data?.items ?? []
}

export async function createConversation(session: SupportSession, firstMessage: string): Promise<SupportConversation> {
  const client = helperClient(session)
  const response = await client.post<ApiResponse<SupportConversation>>("/widget/conversations", {
    first_message: firstMessage,
  })
  if (!response.data.data) throw new Error(response.data.error?.message || "Não foi possível abrir o atendimento")
  return response.data.data
}

export async function getConversation(
  session: SupportSession,
  id: number,
  afterMessageId?: number,
): Promise<SupportConversation> {
  const client = helperClient(session)
  const response = await client.get<ApiResponse<SupportConversation>>(`/widget/conversations/${id}`, {
    params: afterMessageId ? { after_message_id: afterMessageId } : undefined,
  })
  if (!response.data.data) throw new Error(response.data.error?.message || "Atendimento não encontrado")
  return response.data.data
}

export async function sendMessage(session: SupportSession, id: number, body: string): Promise<SupportMessage> {
  const client = helperClient(session)
  const response = await client.post<ApiResponse<SupportMessage>>(`/widget/conversations/${id}/messages`, { body })
  if (!response.data.data) throw new Error(response.data.error?.message || "Falha ao enviar")
  return response.data.data
}

export async function sendAttachment(
  session: SupportSession,
  id: number,
  file: File,
  caption = "",
): Promise<SupportMessage> {
  const client = helperClient(session)
  const form = new FormData()
  form.append("file", file)
  if (caption) form.append("caption", caption)
  const response = await client.post<ApiResponse<SupportMessage>>(`/widget/conversations/${id}/attachments`, form)
  if (!response.data.data) throw new Error(response.data.error?.message || "Falha ao anexar")
  return response.data.data
}

export async function closeConversation(session: SupportSession, id: number): Promise<SupportConversation> {
  const client = helperClient(session)
  const response = await client.post<ApiResponse<SupportConversation>>(`/widget/conversations/${id}/close`)
  if (!response.data.data) throw new Error(response.data.error?.message || "Falha ao encerrar")
  return response.data.data
}
