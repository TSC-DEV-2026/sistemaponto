REPORTS = (
    ("punch", "Ponto"),
    ("journey", "Jornada"),
    ("hour_bank", "Banco de Horas"),
    ("occurrence", "Ocorrências"),
    ("management", "Gestão"),
    ("marking", "Marcações"),
    ("employees", "Funcionários"),
)

REPORT_NAMES = dict(REPORTS)

OCCURRENCE_TITLES = {
    "adjustment": "Correção",
    "punch_entry": "Lançamento",
    "absence": "Falta",
    "absences": "Falta",
    "certificate": "Atestado",
    "certificates": "Atestado",
    "vacation": "Férias",
    "vacations": "Férias",
    "allowance": "Abono",
    "allowances": "Abono",
    "leave": "Afastamento",
    "leaves": "Afastamento",
}

REQUEST_TITLES = {
    "adjustment": "Correção",
    "allowance": "Abono",
    "certificate": "Atestado",
    "leave": "Afastamento",
    "vacation": "Férias",
}

REQUEST_STATUS = {
    "pending": "pendente",
    "approved": "aprovada",
    "rejected": "recusada",
    "cancelled": "cancelada",
}

CLOSING_STATUS = {
    "open": "em conferência",
    "closed": "fechado",
    "cancelled": "cancelado",
}

ENTRY_TITLES = {
    "credit": "Somar ao saldo",
    "debit": "Diminuir o saldo",
    "settlement": "Quitação",
    "balance": "Lançar saldo",
}
