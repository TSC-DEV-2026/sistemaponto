# Log — fotos nas marcações da apuração

**Data:** 2026-12-08  
**Sessão:** ajuste visual / funcional

---

## ✅ O que foi feito

- A lista de marcações do dia (Ver detalhes → Ponto) passa a pedir `qr_url`, `selfie_url` e `face_url`
- Facial: link **Ver foto**
- QR: links **Ver QR** + **Ver foto**
- Rótulos alinhados também nas listagens de marcações do PunchDay

## ✏️ Arquivos modificados

- `frontend/src/components/workforce/PunchDay.tsx`
- `frontend/src/components/workforce/ApuracaoDialog.tsx`

## 🧪 Verificação

- Abrir Ponto → Apurações → Apurar → Ver detalhes → Ponto
- Marcação facial com foto: aparece Ver foto
- Marcação QR com fotos: aparecem Ver QR e Ver foto
